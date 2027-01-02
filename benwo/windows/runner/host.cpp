#include "host.h"

#include <commdlg.h>
#include <dwmapi.h>
#include <mmsystem.h>
#include <shlobj.h>
#include <uiautomation.h>
#include <wrl/client.h>

#include <algorithm>
#include <map>
#include <thread>
#include <vector>

#include "resource.h"

namespace {

using Microsoft::WRL::ComPtr;

constexpr UINT kTray = WM_APP + 41;
constexpr UINT kUrl = WM_APP + 42;
constexpr UINT_PTR kUncloak = 77;
constexpr UINT_PTR kQuit = 78;
constexpr wchar_t kRunKey[] = L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
constexpr wchar_t kRunName[] = L"Benwo";

Host* g_host = nullptr;
HWND g_window = nullptr;

UINT ShowMessage() {
  static const UINT m = RegisterWindowMessageW(L"BENWO_SHOW_MAIN");
  return m;
}

// 资源管理器重启以后，任务栏会喊这一声：图标要重新放上去
UINT TaskbarMessage() {
  static const UINT m = RegisterWindowMessageW(L"TaskbarCreated");
  return m;
}

std::string Utf8(const std::wstring& s) {
  if (s.empty()) return {};
  const int n = WideCharToMultiByte(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), nullptr, 0, nullptr, nullptr);
  std::string o(static_cast<size_t>(n), '\0');
  WideCharToMultiByte(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), o.data(), n, nullptr, nullptr);
  return o;
}

std::wstring Wide(const std::string& s, UINT cp = CP_UTF8, DWORD flags = 0) {
  if (s.empty()) return {};
  const int n = MultiByteToWideChar(cp, flags, s.data(), static_cast<int>(s.size()), nullptr, 0);
  if (n <= 0) return {};
  std::wstring o(static_cast<size_t>(n), L'\0');
  MultiByteToWideChar(cp, flags, s.data(), static_cast<int>(s.size()), o.data(), n);
  return o;
}

const flutter::EncodableValue* Get(const flutter::EncodableValue* a, const char* k) {
  const auto* m = a ? std::get_if<flutter::EncodableMap>(a) : nullptr;
  if (!m) return nullptr;
  const auto i = m->find(flutter::EncodableValue(std::string(k)));
  return i == m->end() ? nullptr : &i->second;
}
std::string Str(const flutter::EncodableValue* a, const char* k) {
  const auto* v = Get(a, k);
  const auto* s = v ? std::get_if<std::string>(v) : nullptr;
  return s ? *s : std::string();
}
bool Flag(const flutter::EncodableValue* a, const char* k) {
  const auto* v = Get(a, k);
  const auto* b = v ? std::get_if<bool>(v) : nullptr;
  return b && *b;
}
HWND Win(const flutter::EncodableValue* a, const char* k) {
  const auto* v = Get(a, k);
  if (!v) return nullptr;
  int64_t n = 0;
  if (const auto* i = std::get_if<int32_t>(v)) n = *i;
  if (const auto* l = std::get_if<int64_t>(v)) n = *l;
  return reinterpret_cast<HWND>(static_cast<LONG_PTR>(n));
}

std::wstring ExeOf(DWORD pid) {
  HANDLE p = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
  if (!p) return {};
  wchar_t buf[1024];
  DWORD n = 1024;
  std::wstring o;
  if (QueryFullProcessImageNameW(p, 0, buf, &n)) o.assign(buf, n);
  CloseHandle(p);
  return o;
}

// 程序文件里登记的名字，比如「微信」。读一次就记住
std::wstring NameOf(const std::wstring& exe) {
  static std::map<std::wstring, std::wstring> known;
  if (exe.empty()) return {};
  const auto i = known.find(exe);
  if (i != known.end()) return i->second;
  std::wstring o;
  DWORD zero = 0;
  const DWORD n = GetFileVersionInfoSizeW(exe.c_str(), &zero);
  if (n) {
    std::vector<BYTE> buf(n);
    struct Lang {
      WORD lang;
      WORD page;
    }* t = nullptr;
    UINT len = 0;
    if (GetFileVersionInfoW(exe.c_str(), 0, n, buf.data()) && VerQueryValueW(buf.data(), L"\\VarFileInfo\\Translation", reinterpret_cast<void**>(&t), &len) && len >= sizeof(Lang)) {
      wchar_t key[80];
      swprintf_s(key, L"\\StringFileInfo\\%04x%04x\\FileDescription", t->lang, t->page);
      wchar_t* s = nullptr;
      if (VerQueryValueW(buf.data(), key, reinterpret_cast<void**>(&s), &len) && s && len > 1) o = s;
    }
  }
  if (known.size() > 300) known.clear();
  known[exe] = o;
  return o;
}

// 商店里装的软件外面套了一层 ApplicationFrameHost，真正的程序在里面
struct Inner {
  DWORD outer;
  DWORD pid;
};
BOOL CALLBACK FindInner(HWND w, LPARAM l) {
  auto* i = reinterpret_cast<Inner*>(l);
  DWORD pid = 0;
  GetWindowThreadProcessId(w, &pid);
  if (pid && pid != i->outer) {
    i->pid = pid;
    return FALSE;
  }
  return TRUE;
}

// 从浏览器的界面里读网址：只在工具栏里找，不进网页内容
void FindEdit(IUIAutomationTreeWalker* walk, IUIAutomationElement* e, int depth, int* left, std::wstring* out) {
  if (depth > 14 || *left <= 0 || !out->empty()) return;
  ComPtr<IUIAutomationElement> c;
  if (FAILED(walk->GetFirstChildElement(e, &c))) return;
  while (c && *left > 0 && out->empty()) {
    --*left;
    CONTROLTYPEID type = 0;
    c->get_CurrentControlType(&type);
    if (type == UIA_EditControlTypeId) {
      ComPtr<IUIAutomationValuePattern> v;
      if (SUCCEEDED(c->GetCurrentPatternAs(UIA_ValuePatternId, IID_PPV_ARGS(&v))) && v) {
        BSTR s = nullptr;
        if (SUCCEEDED(v->get_CurrentValue(&s)) && s) {
          std::wstring t(s, SysStringLen(s));
          if (t.find(L'.') != std::wstring::npos && t.find(L' ') == std::wstring::npos) *out = t;
        }
        if (s) SysFreeString(s);
      }
    } else if (type != UIA_DocumentControlTypeId) {
      FindEdit(walk, c.Get(), depth + 1, left, out);
    }
    ComPtr<IUIAutomationElement> next;
    if (FAILED(walk->GetNextSiblingElement(c.Get(), &next))) break;
    c = next;
  }
}

std::wstring ReadUrl(HWND w) {
  std::wstring out;
  if (FAILED(CoInitializeEx(nullptr, COINIT_MULTITHREADED))) return out;
  {
    ComPtr<IUIAutomation> ui;
    if (SUCCEEDED(CoCreateInstance(CLSID_CUIAutomation, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&ui))) && ui) {
      ComPtr<IUIAutomation2> ui2;
      if (SUCCEEDED(ui.As(&ui2)) && ui2) {
        ui2->put_ConnectionTimeout(1000);
        ui2->put_TransactionTimeout(1000);
      }
      ComPtr<IUIAutomationElement> root;
      ComPtr<IUIAutomationTreeWalker> walk;
      if (SUCCEEDED(ui->ElementFromHandle(w, &root)) && root && SUCCEEDED(ui->get_ControlViewWalker(&walk)) && walk) {
        int left = 500;
        FindEdit(walk.Get(), root.Get(), 0, &left, &out);
      }
    }
  }
  CoUninitialize();
  return out;
}

// 换路页关掉以后，该轮到谁在最前面：找一个还开着的普通窗口
struct Next {
  HWND mine;
  HWND skip;
  HWND found;
};
BOOL CALLBACK FindNext(HWND w, LPARAM l) {
  auto* n = reinterpret_cast<Next*>(l);
  if (w == n->mine || w == n->skip || !IsWindowVisible(w) || IsIconic(w) || GetWindow(w, GW_OWNER) || GetWindowTextLengthW(w) == 0) return TRUE;
  // 一直置顶的小窗（悬浮歌词、录屏条）也跳过
  if (GetWindowLongPtrW(w, GWL_EXSTYLE) & (WS_EX_TOOLWINDOW | WS_EX_TOPMOST | WS_EX_NOACTIVATE)) return TRUE;
  DWORD cloaked = 0;
  DwmGetWindowAttribute(w, DWMWA_CLOAKED, &cloaked, sizeof(cloaked));
  wchar_t cls[64];
  GetClassNameW(w, cls, 64);
  if (cloaked || wcscmp(cls, L"Progman") == 0 || wcscmp(cls, L"WorkerW") == 0) return TRUE;
  n->found = w;
  return FALSE;
}

struct UrlJob {
  std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result;
  std::wstring url;
};

}  // namespace

bool Host::StartHidden() {
  const std::wstring c = GetCommandLineW();
  return c.find(L"--hide") != std::wstring::npos;
}

bool Host::AlreadyRunning() {
  CreateMutexW(nullptr, FALSE, L"Local\\BenwoSingleInstance");
  if (GetLastError() != ERROR_ALREADY_EXISTS) return false;
  AllowSetForegroundWindow(ASFW_ANY);
  PostMessageW(HWND_BROADCAST, ShowMessage(), 0, 0);
  return true;
}

Host::Host(HWND window, flutter::BinaryMessenger* messenger) : window_(window) {
  g_host = this;
  g_window = window;
  channel_ = std::make_unique<flutter::MethodChannel<Value>>(messenger, "benwo/win", &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const flutter::MethodCall<Value>& call, Result result) { OnCall(call, std::move(result)); });
  hook_fg_ = SetWinEventHook(EVENT_SYSTEM_FOREGROUND, EVENT_SYSTEM_FOREGROUND, nullptr, &Host::OnEvent, 0, 0, WINEVENT_OUTOFCONTEXT);
  hook_name_ = SetWinEventHook(EVENT_OBJECT_NAMECHANGE, EVENT_OBJECT_NAMECHANGE, nullptr, &Host::OnEvent, 0, 0, WINEVENT_OUTOFCONTEXT);
  Tray(true);
  // 标题栏跟画面一个颜色（Windows 11 有效，10 上只变深色）
  BOOL dark = TRUE;
  DwmSetWindowAttribute(window_, 20, &dark, sizeof(dark));
  COLORREF ink = RGB(11, 12, 14);
  DwmSetWindowAttribute(window_, 35, &ink, sizeof(ink));
}

Host::~Host() {
  if (hook_fg_) UnhookWinEvent(hook_fg_);
  if (hook_name_) UnhookWinEvent(hook_name_);
  Tray(false);
  PlaySoundW(nullptr, nullptr, 0);
  g_host = nullptr;
}

void CALLBACK Host::OnEvent(HWINEVENTHOOK, DWORD event, HWND hwnd, LONG object, LONG, DWORD, DWORD) {
  if (!g_host) return;
  if (event == EVENT_OBJECT_NAMECHANGE && (object != OBJID_WINDOW || hwnd != GetForegroundWindow())) return;
  g_host->Tell("front");
}

void Host::Tell(const char* what, const std::string& arg) { channel_->InvokeMethod(what, std::make_unique<Value>(arg)); }

flutter::EncodableValue Host::Snap() {
  Map o;
  HWND w = GetForegroundWindow();
  LASTINPUTINFO li{sizeof(LASTINPUTINFO), 0};
  GetLastInputInfo(&li);
  o[Value("idle")] = Value(static_cast<int32_t>((GetTickCount() - li.dwTime) / 1000));
  o[Value("covering")] = Value(covering_);
  o[Value("visible")] = Value(IsWindowVisible(window_) != FALSE);
  if (!w) return Value(o);
  DWORD pid = 0;
  GetWindowThreadProcessId(w, &pid);
  std::wstring exe = ExeOf(pid);
  if (exe.size() > 24 && exe.find(L"ApplicationFrameHost") != std::wstring::npos) {
    Inner in{pid, 0};
    EnumChildWindows(w, &FindInner, reinterpret_cast<LPARAM>(&in));
    if (in.pid) exe = ExeOf(in.pid);
  }
  wchar_t title[512];
  const int n = GetWindowTextW(w, title, 512);
  wchar_t cls[128];
  const int c = GetClassNameW(w, cls, 128);
  RECT r{};
  GetWindowRect(w, &r);
  MONITORINFO mi{};
  mi.cbSize = sizeof(mi);
  GetMonitorInfoW(MonitorFromWindow(w, MONITOR_DEFAULTTONEAREST), &mi);
  // 最大化的普通窗口（任务栏自动隐藏时也会铺满）不算全屏，不然提醒一直不发
  const bool zoomed = IsZoomed(w) && (GetWindowLongPtrW(w, GWL_STYLE) & WS_CAPTION) == WS_CAPTION;
  const bool full = !zoomed && r.left <= mi.rcMonitor.left && r.top <= mi.rcMonitor.top && r.right >= mi.rcMonitor.right && r.bottom >= mi.rcMonitor.bottom;
  o[Value("hwnd")] = Value(static_cast<int64_t>(reinterpret_cast<LONG_PTR>(w)));
  o[Value("own")] = Value(pid == GetCurrentProcessId());
  o[Value("exe")] = Value(Utf8(exe));
  o[Value("title")] = Value(Utf8(std::wstring(title, static_cast<size_t>(std::max(n, 0)))));
  o[Value("cls")] = Value(Utf8(std::wstring(cls, static_cast<size_t>(std::max(c, 0)))));
  o[Value("full")] = Value(full);
  o[Value("desc")] = Value(Utf8(NameOf(exe)));
  return Value(o);
}

void Host::Front() {
  // 盖着的时候被 Win+D 缩下去了：先拿回来
  if (covering_ && IsIconic(window_)) ShowWindow(window_, SW_RESTORE);
  // Windows 不让后台程序随便跳到前面：借一下前台线程
  HWND fg = GetForegroundWindow();
  const DWORD me = GetCurrentThreadId();
  const DWORD other = fg ? GetWindowThreadProcessId(fg, nullptr) : 0;
  INPUT k[2]{};
  k[0].type = INPUT_KEYBOARD;
  k[0].ki.wVk = VK_F24;
  k[1] = k[0];
  k[1].ki.dwFlags = KEYEVENTF_KEYUP;
  SendInput(2, k, sizeof(INPUT));
  if (other && other != me) AttachThreadInput(me, other, TRUE);
  BringWindowToTop(window_);
  SetForegroundWindow(window_);
  if (HWND child = GetWindow(window_, GW_CHILD)) SetFocus(child);
  if (other && other != me) AttachThreadInput(me, other, FALSE);
}

void Host::Cover(HWND target, bool minimize) {
  if (!covering_) {
    was_visible_ = IsWindowVisible(window_) != FALSE;
    place_.length = sizeof(place_);
    GetWindowPlacement(window_, &place_);
    style_ = GetWindowLongPtrW(window_, GWL_STYLE);
    ex_ = GetWindowLongPtrW(window_, GWL_EXSTYLE);
    covering_ = true;
  }
  MONITORINFO mi{};
  mi.cbSize = sizeof(mi);
  GetMonitorInfoW(MonitorFromWindow(target ? target : window_, MONITOR_DEFAULTTOPRIMARY), &mi);
  // 先藏着显示，等 Dart 画好第一帧再露出来，避免闪一下别的页面
  BOOL cloak = TRUE;
  DwmSetWindowAttribute(window_, DWMWA_CLOAK, &cloak, sizeof(cloak));
  SetTimer(window_, kUncloak, 700, nullptr);
  // 本我开在别的虚拟桌面上：先藏一下，再露出来时就在眼前这个桌面，不会把人拽走
  DWORD away = 0;
  DwmGetWindowAttribute(window_, DWMWA_CLOAKED, &away, sizeof(away));
  if (away & 2) ShowWindow(window_, SW_HIDE);
  // 本我自己缩在任务栏时先还原：换了样式以后就认不出它是缩着的了
  if (IsIconic(window_)) ShowWindow(window_, SW_RESTORE);
  SetWindowLongPtrW(window_, GWL_STYLE, static_cast<LONG_PTR>(WS_POPUP) | WS_CLIPCHILDREN);
  cover_ = mi.rcMonitor;
  const RECT& m = cover_;
  SetWindowPos(window_, HWND_TOPMOST, m.left, m.top, m.right - m.left, m.bottom - m.top, SWP_FRAMECHANGED | SWP_SHOWWINDOW);
  // 告诉 Flutter 窗口露出来了，它才接着画
  SendMessageW(window_, WM_SHOWWINDOW, TRUE, 0);
  if (minimize && target) ShowWindowAsync(target, SW_SHOWMINNOACTIVE);
  Front();
}

void Host::Uncover(HWND minimize, HWND back, bool stay) {
  if (!covering_) return;
  covering_ = false;
  // 你已经在用别的窗口了：先记住它，收完自己以后它还在最前面
  HWND using_now = stay ? GetForegroundWindow() : nullptr;
  if (using_now == window_) using_now = nullptr;
  if (minimize) ShowWindowAsync(minimize, SW_MINIMIZE);
  if (!was_visible_) ShowWindow(window_, SW_HIDE);
  // 最小化、最大化交给下面的 SetWindowPlacement，不直接写进样式
  SetWindowLongPtrW(window_, GWL_STYLE, style_ & ~static_cast<LONG_PTR>(WS_VISIBLE | WS_MINIMIZE | WS_MAXIMIZE));
  SetWindowLongPtrW(window_, GWL_EXSTYLE, ex_);
  SetWindowPos(window_, HWND_NOTOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_FRAMECHANGED | SWP_NOACTIVATE);
  if (!was_visible_) place_.showCmd = SW_HIDE;
  // 原来是最小化的，还回到最小化
  if (was_visible_) place_.showCmd = place_.showCmd == SW_SHOWMAXIMIZED ? SW_SHOWMAXIMIZED : place_.showCmd == SW_SHOWMINIMIZED ? SW_SHOWMINNOACTIVE : SW_SHOWNOACTIVATE;
  SetWindowPlacement(window_, &place_);
  // 从另一块缩放不同的屏幕回来时，大小会被改一次：再放一遍
  if (was_visible_ && place_.showCmd == SW_SHOWNOACTIVATE) SetWindowPlacement(window_, &place_);
  if (using_now) {
    if (was_visible_) SetWindowPos(window_, HWND_BOTTOM, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    if (GetForegroundWindow() != using_now) SetForegroundWindow(using_now);
    return;
  }
  HWND go = back;
  if (!go) {
    // 你走开了：把前面让给别的窗口，本我自己不跳出来
    Next n{window_, minimize, nullptr};
    EnumWindows(&FindNext, reinterpret_cast<LPARAM>(&n));
    go = n.found;
    // 用管理员身份开的游戏收不下去，又没有别的窗口：把前面让给桌面，不然它马上又被盖住，走不开
    if (!go && minimize) go = GetShellWindow();
  }
  if (go) {
    if (was_visible_) SetWindowPos(window_, HWND_BOTTOM, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    if (IsIconic(go)) ShowWindowAsync(go, SW_RESTORE);
    SetForegroundWindow(go);
  }
}

void Host::Quit() {
  KillTimer(window_, kQuit);
  quitting_ = true;
  DestroyWindow(window_);
}

void Host::ShowMain() {
  if (covering_) {
    Front();
    return;
  }
  ShowWindow(window_, IsIconic(window_) ? SW_RESTORE : SW_SHOW);
  Front();
  Tell("shown");
}

void Host::Tray(bool add) {
  if (!add) {
    Shell_NotifyIconW(NIM_DELETE, &nid_);
    return;
  }
  nid_.cbSize = sizeof(nid_);
  nid_.hWnd = window_;
  nid_.uID = 1;
  nid_.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
  nid_.uCallbackMessage = kTray;
  nid_.hIcon = static_cast<HICON>(LoadImageW(GetModuleHandleW(nullptr), MAKEINTRESOURCEW(IDI_APP_ICON), IMAGE_ICON, GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON), 0));
  wcscpy_s(nid_.szTip, L"\u672c\u6211");
  Shell_NotifyIconW(NIM_ADD, &nid_);
}

void Host::Balloon(const std::wstring& title, const std::wstring& text) {
  NOTIFYICONDATAW n = nid_;
  n.uFlags = NIF_INFO;
  n.dwInfoFlags = NIIF_USER | NIIF_NOSOUND | NIIF_LARGE_ICON;
  // 大图标要用大尺寸的那张，尺寸不对有的系统整条都不显示
  static HICON big = static_cast<HICON>(LoadImageW(GetModuleHandleW(nullptr), MAKEINTRESOURCEW(IDI_APP_ICON), IMAGE_ICON, GetSystemMetrics(SM_CXICON), GetSystemMetrics(SM_CYICON), 0));
  n.hBalloonIcon = big ? big : nid_.hIcon;
  wcsncpy_s(n.szInfoTitle, title.c_str(), _TRUNCATE);
  wcsncpy_s(n.szInfo, text.c_str(), _TRUNCATE);
  if (!Shell_NotifyIconW(NIM_MODIFY, &n)) {
    n.dwInfoFlags = NIIF_INFO | NIIF_NOSOUND;
    Shell_NotifyIconW(NIM_MODIFY, &n);
  }
}

void Host::Menu() {
  HMENU m = CreatePopupMenu();
  if (!next_.empty()) {
    AppendMenuW(m, MF_STRING, 4, (L"\u4e0b\u4e00\u4ef6\uff1a" + next_).c_str());
    AppendMenuW(m, MF_SEPARATOR, 0, nullptr);
  }
  AppendMenuW(m, MF_STRING, 1, L"\u6253\u5f00\u672c\u6211");
  AppendMenuW(m, MF_STRING, 5, L"\u6551\u5927\u8111");
  AppendMenuW(m, MF_STRING, 2, L"\u4e13\u6ce8\u4e00\u4f1a\u513f");
  AppendMenuW(m, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(m, can_quit_ ? MF_STRING : (MF_STRING | MF_GRAYED), 3, can_quit_ ? L"\u9000\u51fa" : L"\u4e13\u6ce8\u4e2d\uff0c\u5148\u4e0d\u9000\u51fa");
  POINT p{};
  GetCursorPos(&p);
  SetForegroundWindow(window_);
  const int c = TrackPopupMenu(m, TPM_RETURNCMD | TPM_RIGHTBUTTON | TPM_NONOTIFY, p.x, p.y, 0, window_, nullptr);
  DestroyMenu(m);
  if (c == 1) ShowMain();
  if (c == 2 || c == 4 || c == 5) {
    if (!covering_) ShowMain();
    Tell("route", c == 4 ? next_route_ : c == 5 ? std::string("save") : std::string("focusNew"));
  }
  if (c == 3) {
    // 先让 Dart 把记录存好，它存完会叫 quit；万一没回话，两秒后也退
    SetTimer(window_, kQuit, 2000, nullptr);
    Tell("quit");
  }
}

std::optional<LRESULT> Host::Handle(HWND hwnd, UINT msg, WPARAM w, LPARAM l) {
  if (msg == ShowMessage()) {
    ShowMain();
    return 0;
  }
  if (msg == TaskbarMessage()) {
    Tray(true);
    return 0;
  }
  switch (msg) {
    case WM_DPICHANGED:
      // 盖到另一块缩放不同的屏幕上时，系统会建议一个新大小：还是要铺满
      if (covering_) {
        SetWindowPos(hwnd, HWND_TOPMOST, cover_.left, cover_.top, cover_.right - cover_.left, cover_.bottom - cover_.top, SWP_NOACTIVATE);
        return 0;
      }
      break;
    case WM_DISPLAYCHANGE:
      // 盖着的时候拔了屏幕、改了分辨率：按现在这块屏幕重新铺满
      if (covering_) {
        MONITORINFO mi{};
        mi.cbSize = sizeof(mi);
        GetMonitorInfoW(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST), &mi);
        cover_ = mi.rcMonitor;
        SetWindowPos(hwnd, HWND_TOPMOST, cover_.left, cover_.top, cover_.right - cover_.left, cover_.bottom - cover_.top, SWP_NOACTIVATE);
      }
      break;
    case WM_QUERYENDSESSION:
      Tell("save");
      return TRUE;
    case WM_ENDSESSION:
      // 安装新版时请旧的退出：真的退，不是收进托盘
      if (w && (l & ENDSESSION_CLOSEAPP) != 0) {
        quitting_ = true;
        SetTimer(hwnd, kQuit, 500, nullptr);
        return 0;
      }
      break;
    case kTray:
      if (LOWORD(l) == WM_LBUTTONUP) ShowMain();
      if (LOWORD(l) == WM_RBUTTONUP) Menu();
      if (LOWORD(l) == NIN_BALLOONUSERCLICK) {
        ShowMain();
        if (!route_.empty()) Tell("route", route_);
      }
      return 0;
    case kUrl: {
      std::unique_ptr<UrlJob> j(reinterpret_cast<UrlJob*>(l));
      j->result->Success(Value(Utf8(j->url)));
      return 0;
    }
    case WM_TIMER:
      if (w == kUncloak) {
        KillTimer(hwnd, kUncloak);
        BOOL cloak = FALSE;
        DwmSetWindowAttribute(hwnd, DWMWA_CLOAK, &cloak, sizeof(cloak));
        return 0;
      }
      if (w == kQuit) {
        Quit();
        return 0;
      }
      break;
    case WM_CLOSE:
      // 关窗口只是收起来，它还守着；真要退出在托盘图标上点右键
      if (!quitting_) {
        if (covering_) {
          Tell("close");
        } else {
          ShowWindow(hwnd, SW_HIDE);
          Tell("hidden");
        }
        return 0;
      }
      break;
    case WM_GETMINMAXINFO:
      if (!covering_) {
        const double k = GetDpiForWindow(hwnd) / 96.0;
        auto* i = reinterpret_cast<MINMAXINFO*>(l);
        i->ptMinTrackSize.x = static_cast<LONG>(420 * k);
        i->ptMinTrackSize.y = static_cast<LONG>(600 * k);
        return 0;
      }
      break;
    case WM_ERASEBKGND: {
      RECT r;
      GetClientRect(hwnd, &r);
      HBRUSH b = CreateSolidBrush(RGB(11, 12, 14));
      FillRect(reinterpret_cast<HDC>(w), &r, b);
      DeleteObject(b);
      return 1;
    }
  }
  return std::nullopt;
}

void Host::OnCall(const flutter::MethodCall<Value>& call, Result result) {
  const std::string& m = call.method_name();
  const Value* a = call.arguments();
  if (m == "snap") return result->Success(Snap());
  if (m == "url") {
    HWND w = Win(a, "hwnd");
    auto* job = new UrlJob{std::move(result), L""};
    std::thread([w, job] {
      job->url = ReadUrl(w);
      if (!PostMessageW(g_window, kUrl, 0, reinterpret_cast<LPARAM>(job))) delete job;
    }).detach();
    return;
  }
  if (m == "cover") {
    Cover(Win(a, "hwnd"), Flag(a, "minimize"));
    return result->Success();
  }
  if (m == "reveal") {
    KillTimer(window_, kUncloak);
    BOOL cloak = FALSE;
    DwmSetWindowAttribute(window_, DWMWA_CLOAK, &cloak, sizeof(cloak));
    return result->Success();
  }
  if (m == "uncover") {
    Uncover(Win(a, "minimize"), Win(a, "back"), Flag(a, "stay"));
    // 收回托盘以后告诉 Flutter 没人在看，别再画（还原大小时它会以为窗口露出来了）
    if (!IsWindowVisible(window_)) SendMessageW(window_, WM_SHOWWINDOW, FALSE, 0);
    return result->Success();
  }
  if (m == "front") {
    Front();
    return result->Success();
  }
  if (m == "show") {
    ShowMain();
    return result->Success();
  }
  if (m == "minimize") {
    if (HWND w = Win(a, "hwnd")) ShowWindowAsync(w, SW_MINIMIZE);
    return result->Success();
  }
  if (m == "next") {
    next_ = Wide(Str(a, "text"));
    next_route_ = Str(a, "route");
    return result->Success();
  }
  if (m == "canQuit") {
    can_quit_ = Flag(a, "on");
    return result->Success();
  }
  if (m == "sound") {
    const std::wstring p = Wide(Str(a, "path"));
    if (p.empty()) {
      PlaySoundW(nullptr, nullptr, 0);
    } else {
      PlaySoundW(p.c_str(), nullptr, SND_FILENAME | SND_ASYNC | SND_NODEFAULT | (Flag(a, "loop") ? SND_LOOP : 0u));
    }
    return result->Success();
  }
  if (m == "notify") {
    route_ = Str(a, "route");
    Balloon(Wide(Str(a, "title")), Wide(Str(a, "text")));
    return result->Success();
  }
  if (m == "autostart") {
    if (const auto* v = Get(a, "on")) {
      const auto* on = std::get_if<bool>(v);
      HKEY k = nullptr;
      if (on && RegCreateKeyExW(HKEY_CURRENT_USER, kRunKey, 0, nullptr, 0, KEY_SET_VALUE, nullptr, &k, nullptr) == ERROR_SUCCESS) {
        if (*on) {
          wchar_t exe[MAX_PATH];
          GetModuleFileNameW(nullptr, exe, MAX_PATH);
          const std::wstring c = L"\"" + std::wstring(exe) + L"\" --hide";
          RegSetValueExW(k, kRunName, 0, REG_SZ, reinterpret_cast<const BYTE*>(c.c_str()), static_cast<DWORD>((c.size() + 1) * sizeof(wchar_t)));
        } else {
          RegDeleteValueW(k, kRunName);
        }
        RegCloseKey(k);
      }
    }
    return result->Success(Value(RegGetValueW(HKEY_CURRENT_USER, kRunKey, kRunName, RRF_RT_REG_SZ, nullptr, nullptr, nullptr) == ERROR_SUCCESS));
  }
  if (m == "pick") {
    wchar_t file[2048] = L"";
    OPENFILENAMEW o{};
    o.lStructSize = sizeof(o);
    o.hwndOwner = window_;
    const bool json = Str(a, "kind") == "json";
    o.lpstrFilter = json ? L"\u5907\u4efd\u6587\u4ef6 (*.json)\0*.json\0" : L"\u7eaf\u6587\u672c\u4e66 (*.txt)\0*.txt\0";
    o.lpstrFile = file;
    o.nMaxFile = 2048;
    o.Flags = OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR | OFN_HIDEREADONLY;
    return result->Success(Value(GetOpenFileNameW(&o) ? Utf8(file) : std::string()));
  }
  if (m == "decode") {
    // 中文 txt 多半是 GB18030：先按 UTF-8 严格试，不行再按它
    const auto* v = Get(a, "bytes");
    const auto* b = v ? std::get_if<std::vector<uint8_t>>(v) : nullptr;
    if (!b) return result->Success(Value(std::string()));
    std::string raw(b->begin(), b->end());
    if (raw.size() >= 2 && static_cast<uint8_t>(raw[0]) == 0xFF && static_cast<uint8_t>(raw[1]) == 0xFE) {
      const std::wstring w16(reinterpret_cast<const wchar_t*>(raw.data() + 2), (raw.size() - 2) / 2);
      return result->Success(Value(Utf8(w16)));
    }
    if (raw.rfind("\xEF\xBB\xBF", 0) == 0) raw.erase(0, 3);
    std::wstring t = Wide(raw, CP_UTF8, MB_ERR_INVALID_CHARS);
    if (t.empty()) t = Wide(raw, 54936);
    return result->Success(Value(Utf8(t)));
  }
  if (m == "open") {
    const std::wstring p = Wide(Str(a, "path"));
    // 打开的软件可以自己跳到前面
    AllowSetForegroundWindow(ASFW_ANY);
    const auto r = reinterpret_cast<INT_PTR>(ShellExecuteW(window_, L"open", p.c_str(), nullptr, nullptr, SW_SHOWNORMAL));
    return result->Success(Value(r > 32));
  }
  if (m == "resolve") {
    // 开始菜单里的快捷方式指向哪个程序
    Map o;
    const auto* v = Get(a, "paths");
    const auto* l = v ? std::get_if<flutter::EncodableList>(v) : nullptr;
    if (l) {
      for (const auto& e : *l) {
        const auto* s = std::get_if<std::string>(&e);
        if (!s) continue;
        ComPtr<IShellLinkW> link;
        ComPtr<IPersistFile> file;
        wchar_t exe[MAX_PATH] = L"";
        if (SUCCEEDED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&link))) && SUCCEEDED(link.As(&file)) && SUCCEEDED(file->Load(Wide(*s).c_str(), STGM_READ)) &&
            SUCCEEDED(link->GetPath(exe, MAX_PATH, nullptr, 0)) && exe[0]) {
          o[Value(*s)] = Value(Utf8(exe));
        }
      }
    }
    return result->Success(Value(o));
  }
  if (m == "quit") {
    result->Success();
    // 回完话再关
    SetTimer(window_, kQuit, 30, nullptr);
    return;
  }
  result->NotImplemented();
}
