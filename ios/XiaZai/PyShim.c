// 内嵌的 Python 3.13：启动解释器、调用 ios_bridge，以及给 Python 用的 _iosnative 模块（执行 JS）
#define PY_SSIZE_T_CLEAN
#include <Python/Python.h>
#include <stdlib.h>
#include <string.h>
#include "PyShim.h"

static xz_js_eval_fn g_js = NULL;
static PyObject *g_dispatch = NULL;

void py_set_js(xz_js_eval_fn fn) { g_js = fn; }

void py_free(char *p) { free(p); }

// ---------------------------------------------------------------- _iosnative.js_eval(code) -> str
static PyObject *ios_js_eval(PyObject *self, PyObject *args) {
    const char *code = NULL;
    if (!PyArg_ParseTuple(args, "s", &code)) return NULL;
    if (!g_js) return PyUnicode_FromString("__JSERR__:没有 JS 引擎");
    char *copy = strdup(code);
    char *out = NULL;
    Py_BEGIN_ALLOW_THREADS          // JS 可能跑几秒：期间放开 GIL，别的下载线程照常跑
    out = g_js(copy);
    Py_END_ALLOW_THREADS
    free(copy);
    if (!out) return PyUnicode_FromString("__JSERR__:JS 引擎没有返回");
    PyObject *r = PyUnicode_DecodeUTF8(out, (Py_ssize_t)strlen(out), "replace");
    free(out);
    return r;
}

static PyMethodDef ios_methods[] = {
    {"js_eval", ios_js_eval, METH_VARARGS, "Run JavaScript with JavaScriptCore"},
    {NULL, NULL, 0, NULL}
};

static struct PyModuleDef ios_module = {PyModuleDef_HEAD_INIT, "_iosnative", NULL, -1, ios_methods};

static PyObject *PyInit__iosnative(void) { return PyModule_Create(&ios_module); }

// ---------------------------------------------------------------- 启动
static char *fmt_err(const char *what) {
    char buf[2048];
    snprintf(buf, sizeof buf, "%s", what);
    if (PyErr_Occurred()) {
        PyObject *t, *v, *tb;
        PyErr_Fetch(&t, &v, &tb);
        PyErr_NormalizeException(&t, &v, &tb);
        PyObject *s = v ? PyObject_Str(v) : NULL;
        const char *m = s ? PyUnicode_AsUTF8(s) : NULL;
        if (m) snprintf(buf, sizeof buf, "%s: %s", what, m);
        Py_XDECREF(s); Py_XDECREF(t); Py_XDECREF(v); Py_XDECREF(tb);
        PyErr_Clear();
    }
    return strdup(buf);
}

static int add_path(PyObject *path, int pos, const char *dir) {
    PyObject *s = PyUnicode_FromString(dir);
    if (!s) return -1;
    int r = PyList_Insert(path, pos, s);
    Py_DECREF(s);
    return r;
}

int py_start(const char *res, char **err) {
    if (err) *err = NULL;
    if (Py_IsInitialized()) return 0;
    char home[1024], app[1024], pkgs[1024];
    snprintf(home, sizeof home, "%s/python", res);
    snprintf(app, sizeof app, "%s/pyapp", res);
    snprintf(pkgs, sizeof pkgs, "%s/app_packages", res);

    PyImport_AppendInittab("_iosnative", PyInit__iosnative);

    PyPreConfig pre;
    PyPreConfig_InitIsolatedConfig(&pre);
    pre.utf8_mode = 1;
    PyStatus st = Py_PreInitialize(&pre);
    if (PyStatus_Exception(st)) { if (err) *err = strdup(st.err_msg ? st.err_msg : "预初始化失败"); return 1; }

    PyConfig cfg;
    PyConfig_InitIsolatedConfig(&cfg);
    cfg.buffered_stdio = 0;
    cfg.write_bytecode = 0;
    cfg.install_signal_handlers = 1;
#if PY_VERSION_HEX >= 0x030D0000
    cfg.use_system_logger = 1;      // print 输出进系统日志（Xcode / 控制台里能看到）
#endif
    st = PyConfig_SetBytesString(&cfg, &cfg.home, home);
    if (PyStatus_Exception(st)) goto fail;
    st = Py_InitializeFromConfig(&cfg);
    if (PyStatus_Exception(st)) goto fail;
    PyConfig_Clear(&cfg);

    PyObject *path = PySys_GetObject("path");      // 借用引用
    if (!path || add_path(path, 0, app) || add_path(path, 1, pkgs)) {
        if (err) *err = fmt_err("设置 sys.path 失败");
        return 2;
    }
    PyObject *mod = PyImport_ImportModule("ios_bridge");
    if (!mod) { if (err) *err = fmt_err("导入 ios_bridge 失败"); return 3; }
    g_dispatch = PyObject_GetAttrString(mod, "dispatch");
    Py_DECREF(mod);
    if (!g_dispatch) { if (err) *err = fmt_err("找不到 dispatch"); return 4; }
    PyEval_SaveThread();            // 放开 GIL：之后各线程用 PyGILState_Ensure 进来
    return 0;

fail:
    if (err) *err = strdup(st.err_msg ? st.err_msg : "Python 启动失败");
    PyConfig_Clear(&cfg);
    return 1;
}

char *py_call(const char *name, const char *json) {
    if (!g_dispatch) return strdup("{\"error\":\"Python 还没启动\"}");
    PyGILState_STATE g = PyGILState_Ensure();
    char *out = NULL;
    PyObject *r = PyObject_CallFunction(g_dispatch, "ss", name, json);
    if (r && PyUnicode_Check(r)) {
        const char *s = PyUnicode_AsUTF8(r);
        out = strdup(s ? s : "{}");
    } else {
        char *e = fmt_err("Python 调用出错");
        size_t n = strlen(e) + 64;
        out = malloc(n);
        // 转义引号，保证还是合法 JSON
        char *q = out; *q++ = '{'; strcpy(q, "\"error\":\""); q += strlen(q);
        for (char *p = e; *p && (size_t)(q - out) < n - 4; p++) { if (*p == '"' || *p == '\\') *q++ = '\''; else if (*p == '\n') *q++ = ' '; else *q++ = *p; }
        strcpy(q, "\"}");
        free(e);
    }
    Py_XDECREF(r);
    PyGILState_Release(g);
    return out;
}
