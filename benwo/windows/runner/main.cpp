#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // 已经开着一个：叫它出来，这一个退出
  if (Host::AlreadyRunning()) return EXIT_SUCCESS;

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  // 开在屏幕中间
  const UINT dpi = ::GetDpiForSystem();
  const int w = ::GetSystemMetrics(SM_CXSCREEN) * 96 / static_cast<int>(dpi);
  const int h = ::GetSystemMetrics(SM_CYSCREEN) * 96 / static_cast<int>(dpi);
  const int ww = w > 1320 ? 1240 : w * 94 / 100;
  const int hh = h > 880 ? 800 : h * 88 / 100;
  Win32Window::Point origin(static_cast<unsigned>((w - ww) / 2), static_cast<unsigned>((h - hh) / 2 - 10 > 0 ? (h - hh) / 2 - 10 : 0));
  Win32Window::Size size(static_cast<unsigned>(ww), static_cast<unsigned>(hh));
  if (!window.Create(L"\u672c\u6211", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
