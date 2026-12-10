// Swift 调 Python 用的几个 C 函数（这个头文件不引用 Python.h，Swift 这边只看到下面这些）
#ifndef PYSHIM_H
#define PYSHIM_H

/// Python 要执行 JS 时回调 Swift：收脚本，返回 malloc 出来的结果字符串（出错时以 "__JSERR__:" 开头）
typedef char *_Nullable (*xz_js_eval_fn)(const char *_Nonnull code);

void py_set_js(xz_js_eval_fn _Nonnull fn);

/// 启动 Python（只调一次）。resource_path：App 包的资源目录。成功返回 0；失败返回非 0，*err 里是原因（要 py_free）
int py_start(const char *_Nonnull resource_path, char *_Nullable *_Nullable err);

/// 调 ios_bridge.dispatch(name, json)，返回 JSON 字符串（要 py_free）。可以在任何线程调用。
char *_Nullable py_call(const char *_Nonnull name, const char *_Nonnull json);

void py_free(char *_Nullable p);

#endif
