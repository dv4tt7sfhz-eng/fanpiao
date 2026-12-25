#ifndef RUNNER_HOST_H_
#define RUNNER_HOST_H_

// 本我在 Windows 上要用的系统功能：看前台是哪个窗口、整屏盖住、托盘图标、声音、开机启动。
// 判断都在 Dart 里（lib/win/），这里只做「手和眼」。

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <windows.h>
#include <shellapi.h>

#include <memory>
#include <optional>
#include <string>

class Host {
 public:
  Host(HWND window, flutter::BinaryMessenger* messenger);
  ~Host();

  // 主窗口的消息先给这里看一眼；处理了就返回值
  std::optional<LRESULT> Handle(HWND hwnd, UINT msg, WPARAM w, LPARAM l);

  // 开机时跟着启动，先不露面
  static bool StartHidden();
  // 已经开着一个时，叫它出来。返回 true 表示这一个该退出
  static bool AlreadyRunning();

 private:
  using Value = flutter::EncodableValue;
  using Map = flutter::EncodableMap;
  using Result = std::unique_ptr<flutter::MethodResult<Value>>;

  void OnCall(const flutter::MethodCall<Value>& call, Result result);
  Value Snap();
  void Cover(HWND target, bool minimize);
  void Uncover(HWND minimize, HWND back, bool stay);
  void Quit();
  void ShowMain();
  void Front();
  void Tray(bool add);
  void Balloon(const std::wstring& title, const std::wstring& text);
  void Menu();
  void Tell(const char* what, const std::string& arg = "");

  static void CALLBACK OnEvent(HWINEVENTHOOK hook, DWORD event, HWND hwnd, LONG object, LONG child, DWORD thread, DWORD time);

  HWND window_;
  std::unique_ptr<flutter::MethodChannel<Value>> channel_;
  HWINEVENTHOOK hook_fg_ = nullptr;
  HWINEVENTHOOK hook_name_ = nullptr;
  NOTIFYICONDATAW nid_{};
  bool covering_ = false;
  bool was_visible_ = false;
  bool quitting_ = false;
  bool can_quit_ = true;
  LONG_PTR style_ = 0;
  LONG_PTR ex_ = 0;
  WINDOWPLACEMENT place_{};
  RECT cover_{};
  std::string route_;
  std::wstring next_;  // 托盘菜单里的「下一件」
  std::string next_route_;
};

#endif  // RUNNER_HOST_H_
