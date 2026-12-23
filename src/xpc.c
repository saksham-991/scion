/* xpc.c - a minimal libxpc for scion: there are no XPC services or mach connections here.
 * Objects are tagged, arena-allocated records (never freed); connections are inert (event
 * handlers are stored but never invoked); activities never run; dictionaries and arrays
 * are real containers so code that builds and reads its own messages behaves sanely. */
typedef struct xpc_object *xpc_object_t;

typedef __INTPTR_TYPE__ ptrdiff_t_;
typedef unsigned long size_t_;

extern int strcmp(const char *, const char *);
extern void *memcpy(void *, const void *, unsigned long);
extern int getpid(void);

enum { K_NULL, K_BOOL, K_INT64, K_UINT64, K_DOUBLE, K_STRING, K_DATA, K_DATE,
       K_DICT, K_ARRAY, K_CONN, K_ERROR, K_ENDPOINT, K_SHMEM, K_ACTIVITY };
struct kv { const char *key; xpc_object_t val; };
struct xpc_object {
    void *isa;   /* XPC objects are ObjC objects on Darwin (OS_xpc_*): give them a real class */
    int kind;
    const char *str;
    const void *bytes; unsigned long len;
    long long i64; unsigned long long u64; double dbl; int b;
    struct kv *pairs; unsigned count, cap;
    xpc_object_t *items; unsigned icount, icap;
    void *handler;
};

/* type objects: code compares xpc_get_type(x) == XPC_TYPE_*, i.e. addresses of these */
struct xpc_type_obj { int kind; };
const struct xpc_type_obj _xpc_type_null = {K_NULL}, _xpc_type_bool = {K_BOOL},
    _xpc_type_int64 = {K_INT64}, _xpc_type_uint64 = {K_UINT64}, _xpc_type_double = {K_DOUBLE},
    _xpc_type_string = {K_STRING}, _xpc_type_data = {K_DATA}, _xpc_type_date = {K_DATE},
    _xpc_type_dictionary = {K_DICT}, _xpc_type_array = {K_ARRAY},
    _xpc_type_connection = {K_CONN}, _xpc_type_error = {K_ERROR},
    _xpc_type_endpoint = {K_ENDPOINT}, _xpc_type_shmem = {K_SHMEM},
    _xpc_type_activity = {K_ACTIVITY};

/* error singletons: imports read the pointer through the symbol's address */
static struct xpc_object err_interrupted = { .kind = K_ERROR, .str = "Connection interrupted" };
static struct xpc_object err_invalid = { .kind = K_ERROR, .str = "Connection invalid" };
static struct xpc_object err_termination = { .kind = K_ERROR, .str = "Connection terminated" };
xpc_object_t xpc_error_connection_interrupted = &err_interrupted;
xpc_object_t xpc_error_connection_invalid = &err_invalid;
xpc_object_t xpc_error_termination_imminent = &err_termination;
const char *const _xpc_error_key_description = "XPCErrorDescription";

/* arena: XPC objects are small and never freed */
static char arena[1 << 20];
static unsigned long arena_used;
static void *ax(unsigned long n) {
    n = (n + 15) & ~15UL;
    if (arena_used + n > sizeof arena) return 0;
    void *p = arena + arena_used; arena_used += n;
    return p;
}
static const char *astr(const char *s) {
    if (!s) return 0;
    unsigned long n = 0; while (s[n]) n++;
    char *p = ax(n + 1); if (!p) return 0;
    for (unsigned long i = 0; i <= n; i++) p[i] = s[i];
    return p;
}
static xpc_object_t newobj(int kind);

/* XPC objects are ObjC objects on Darwin (OS_xpc_object/OS_xpc_connection...): WebKit sends
 * them retain/release. Register a real class with the guest runtime and make every XPC
 * object an instance of it; the arena objects are immortal, so retain/copy return self and
 * release/dealloc do nothing. The runtime entry points are resolved at runtime through
 * dlopen/dlsym (libSystem must not link against libobjc: that would be a dependency cycle,
 * and ld64.lld crashes when undefined symbols are allowed). */
extern void *dlopen(const char *, int);
extern void *dlsym(void *, const char *);
typedef void *(*fn_getClass)(const char *);
typedef void *(*fn_allocClass)(void *, const char *, unsigned long);
typedef void (*fn_registerClass)(void *);
typedef void *(*fn_sel)(const char *);
typedef int (*fn_addMethod)(void *, void *, void *, const char *);
static void *xpc_class;
static int xpc_class_setup;
static void *xpc_obj_retain(void *self, void *sel) { (void)sel; return self; }
static void xpc_obj_release(void *self, void *sel) { (void)self; (void)sel; }
static void xpc_obj_autorelease(void *self, void *sel) { (void)sel; }
static void xpc_obj_dealloc(void *self, void *sel) { (void)self; (void)sel; }
static void *xpc_obj_copy(void *self, void *sel) { (void)sel; return self; }
static void ensure_class(void) {
    if (xpc_class || xpc_class_setup) return;
    xpc_class_setup = 1;
    void *h = dlopen("libobjc.A.dylib", 2 /* RTLD_NOW */);
    if (!h) return;
    fn_getClass getClass = (fn_getClass)dlsym(h, "objc_getClass");
    fn_allocClass allocPair = (fn_allocClass)dlsym(h, "objc_allocateClassPair");
    fn_registerClass regPair = (fn_registerClass)dlsym(h, "objc_registerClassPair");
    fn_sel sel = (fn_sel)dlsym(h, "sel_registerName");
    fn_addMethod addMethod = (fn_addMethod)dlsym(h, "class_addMethod");
    if (!getClass || !allocPair || !regPair || !sel || !addMethod) return;
    void *base = getClass("NSObject");
    if (!base) return;
    void *c = allocPair(base, "OS_xpc_object", 0);
    if (!c) return;
    addMethod(c, sel("retain"), (void *)xpc_obj_retain, "@@:");
    addMethod(c, sel("release"), (void *)xpc_obj_release, "v@:");
    addMethod(c, sel("autorelease"), (void *)xpc_obj_autorelease, "@@:");
    addMethod(c, sel("dealloc"), (void *)xpc_obj_dealloc, "v@:");
    addMethod(c, sel("copy"), (void *)xpc_obj_copy, "@@:");
    addMethod(c, sel("copyWithZone:"), (void *)xpc_obj_copy, "@@:^v");
    regPair(c);
    xpc_class = c;
    err_interrupted.isa = c; err_invalid.isa = c; err_termination.isa = c;
}
static xpc_object_t newobj(int kind) {
    ensure_class();
    struct xpc_object *o = ax(sizeof *o); if (!o) return 0;
    unsigned char *p = (unsigned char *)o;
    for (unsigned long i = 0; i < sizeof *o; i++) p[i] = 0;
    o->isa = xpc_class;
    o->kind = kind;
    return o;
}
static void dict_set(xpc_object_t d, const char *key, xpc_object_t v) {
    if (!d || d->kind != K_DICT || !key) return;
    for (unsigned i = 0; i < d->count; i++)
        if (!strcmp(d->pairs[i].key, key)) { d->pairs[i].val = v; return; }
    if (d->count == d->cap) {
        unsigned nc = d->cap ? d->cap * 2 : 8;
        struct kv *np = ax(nc * sizeof *np); if (!np) return;
        for (unsigned i = 0; i < d->count; i++) np[i] = d->pairs[i];
        d->pairs = np; d->cap = nc;
    }
    d->pairs[d->count].key = astr(key);
    d->pairs[d->count].val = v;
    d->count++;
}
static xpc_object_t dict_get(xpc_object_t d, const char *key) {
    if (!d || !key) return 0;
    if (d->kind == K_ERROR) return !strcmp(key, "XPCErrorDescription") ? d : 0;
    if (d->kind != K_DICT) return 0;
    for (unsigned i = 0; i < d->count; i++)
        if (!strcmp(d->pairs[i].key, key)) return d->pairs[i].val;
    return 0;
}
static void arr_add(xpc_object_t a, xpc_object_t v) {
    if (!a || a->kind != K_ARRAY) return;
    if (a->icount == a->icap) {
        unsigned nc = a->icap ? a->icap * 2 : 8;
        xpc_object_t *ni = ax(nc * sizeof *ni); if (!ni) return;
        for (unsigned i = 0; i < a->icount; i++) ni[i] = a->items[i];
        a->items = ni; a->icap = nc;
    }
    a->items[a->icount++] = v;
}
static xpc_object_t numobj(int kind, long long i64, unsigned long long u64, double dbl, int b) {
    struct xpc_object *o = newobj(kind); if (!o) return 0;
    o->i64 = i64; o->u64 = u64; o->dbl = dbl; o->b = b;
    return o;
}
static xpc_object_t strobj(const char *s) {
    struct xpc_object *o = newobj(K_STRING); if (!o) return 0;
    o->str = astr(s ? s : "");
    return o;
}

struct block_layout { void *isa; int flags; int reserved; void *invoke; void *descriptor; };
static void invoke_block1(void *b, void *a) {
    if (b) ((void (*)(void *, void *))((struct block_layout *)b)->invoke)(b, a);
}
static void invoke_block2(void *b, unsigned long a, void *v) {
    if (b) ((unsigned char (*)(void *, unsigned long, void *))((struct block_layout *)b)->invoke)(b, a, v);
}

const struct xpc_type_obj *xpc_get_type(xpc_object_t o) {
    if (!o) return &_xpc_type_null;
    switch (o->kind) {
    case K_BOOL: return &_xpc_type_bool;
    case K_INT64: return &_xpc_type_int64;
    case K_UINT64: return &_xpc_type_uint64;
    case K_DOUBLE: return &_xpc_type_double;
    case K_STRING: return &_xpc_type_string;
    case K_DATA: return &_xpc_type_data;
    case K_DATE: return &_xpc_type_date;
    case K_DICT: return &_xpc_type_dictionary;
    case K_ARRAY: return &_xpc_type_array;
    case K_CONN: return &_xpc_type_connection;
    case K_ERROR: return &_xpc_type_error;
    case K_ENDPOINT: return &_xpc_type_endpoint;
    case K_SHMEM: return &_xpc_type_shmem;
    case K_ACTIVITY: return &_xpc_type_activity;
    default: return &_xpc_type_null;
    }
}
xpc_object_t xpc_retain(xpc_object_t o) { return o; }
void xpc_release(xpc_object_t o) { (void)o; }

/* ============================================================== connections (inert) */
xpc_object_t xpc_connection_create_mach_service(const char *name, void *queue, unsigned long flags) {
    (void)name; (void)queue; (void)flags; return newobj(K_CONN);
}
xpc_object_t xpc_connection_create(const char *name, void *queue) {
    (void)name; (void)queue; return newobj(K_CONN);
}
xpc_object_t xpc_connection_create_from_endpoint(xpc_object_t endpoint) {
    (void)endpoint; return newobj(K_CONN);
}
xpc_object_t xpc_endpoint_create(xpc_object_t conn) { (void)conn; return newobj(K_ENDPOINT); }
void xpc_connection_set_event_handler(xpc_object_t c, void *handler) { if (c) c->handler = handler; }
void xpc_connection_set_target_queue(xpc_object_t c, void *q) { (void)c; (void)q; }
void xpc_connection_set_bootstrap(xpc_object_t c, xpc_object_t b) { (void)c; (void)b; }
void xpc_connection_set_oneshot_instance(xpc_object_t c, void *i) { (void)c; (void)i; }
void xpc_connection_activate(xpc_object_t c) { (void)c; }
void xpc_connection_resume(xpc_object_t c) { (void)c; }
void xpc_connection_suspend(xpc_object_t c) { (void)c; }
void xpc_connection_cancel(xpc_object_t c) { (void)c; }
void xpc_connection_kill(xpc_object_t c, int sig) { (void)c; (void)sig; }
void xpc_connection_send_message(xpc_object_t c, xpc_object_t msg) { (void)c; (void)msg; }
void xpc_connection_send_message_with_reply(xpc_object_t c, xpc_object_t msg, void *queue, void *handler) {
    (void)c; (void)msg; (void)queue; invoke_block1(handler, &err_invalid);
}
xpc_object_t xpc_connection_send_message_with_reply_sync(xpc_object_t c, xpc_object_t msg) {
    (void)c; (void)msg; return &err_invalid;
}
int xpc_connection_get_pid(xpc_object_t c) { (void)c; return getpid(); }
void xpc_connection_get_audit_token(xpc_object_t c, unsigned *token) {
    (void)c; if (token) for (int i = 0; i < 8; i++) token[i] = 0;
}
xpc_object_t xpc_connection_copy_entitlement_value(xpc_object_t c, const char *name) {
    (void)c; (void)name; return 0;
}
const char *xpc_connection_copy_invalidation_reason(xpc_object_t c) { (void)c; return 0; }

/* ============================================================== dictionaries */
xpc_object_t xpc_dictionary_create(const char **keys, xpc_object_t *vals, unsigned long n) {
    xpc_object_t d = newobj(K_DICT);
    if (keys) for (unsigned long i = 0; i < n; i++) dict_set(d, keys[i], vals ? vals[i] : 0);
    return d;
}
xpc_object_t xpc_dictionary_create_empty(void) { return newobj(K_DICT); }
xpc_object_t xpc_dictionary_create_reply(xpc_object_t msg) { (void)msg; return newobj(K_DICT); }
void xpc_dictionary_set_value(xpc_object_t d, const char *key, xpc_object_t v) { dict_set(d, key, v); }
xpc_object_t xpc_dictionary_get_value(xpc_object_t d, const char *key) { return dict_get(d, key); }
void xpc_dictionary_set_string(xpc_object_t d, const char *key, const char *s) { dict_set(d, key, strobj(s)); }
const char *xpc_dictionary_get_string(xpc_object_t d, const char *key) {
    xpc_object_t v = dict_get(d, key);
    return v && v->kind == K_STRING ? v->str : 0;
}
void xpc_dictionary_set_bool(xpc_object_t d, const char *key, int b) { dict_set(d, key, numobj(K_BOOL, 0, 0, 0, b != 0)); }
int xpc_dictionary_get_bool(xpc_object_t d, const char *key) {
    xpc_object_t v = dict_get(d, key); return v && v->kind == K_BOOL ? v->b : 0;
}
void xpc_dictionary_set_int64(xpc_object_t d, const char *key, long long v) { dict_set(d, key, numobj(K_INT64, v, 0, 0, 0)); }
long long xpc_dictionary_get_int64(xpc_object_t d, const char *key) {
    xpc_object_t v = dict_get(d, key); return v && v->kind == K_INT64 ? v->i64 : 0;
}
void xpc_dictionary_set_uint64(xpc_object_t d, const char *key, unsigned long long v) { dict_set(d, key, numobj(K_UINT64, 0, v, 0, 0)); }
unsigned long long xpc_dictionary_get_uint64(xpc_object_t d, const char *key) {
    xpc_object_t v = dict_get(d, key); return v && v->kind == K_UINT64 ? v->u64 : 0;
}
void xpc_dictionary_set_double(xpc_object_t d, const char *key, double v) { dict_set(d, key, numobj(K_DOUBLE, 0, 0, v, 0)); }
double xpc_dictionary_get_double(xpc_object_t d, const char *key) {
    xpc_object_t v = dict_get(d, key); return v && v->kind == K_DOUBLE ? v->dbl : 0.0;
}
void xpc_dictionary_set_data(xpc_object_t d, const char *key, const void *bytes, unsigned long len) {
    xpc_object_t v = newobj(K_DATA);
    if (v) { v->bytes = bytes; v->len = len; }
    dict_set(d, key, v);
}
const void *xpc_dictionary_get_data(xpc_object_t d, const char *key, unsigned long *len) {
    xpc_object_t v = dict_get(d, key);
    if (v && v->kind == K_DATA) { if (len) *len = v->len; return v->bytes; }
    if (len) *len = 0;
    return 0;
}
xpc_object_t xpc_dictionary_get_array(xpc_object_t d, const char *key) {
    xpc_object_t v = dict_get(d, key); return v && v->kind == K_ARRAY ? v : 0;
}
void xpc_dictionary_set_fd(xpc_object_t d, const char *key, int fd) { dict_set(d, key, numobj(K_INT64, fd, 0, 0, 0)); }
int xpc_dictionary_dup_fd(xpc_object_t d, const char *key) {
    xpc_object_t v = dict_get(d, key); return v && v->kind == K_INT64 ? (int)v->i64 : -1;
}
void xpc_dictionary_set_mach_send(xpc_object_t d, const char *key, unsigned port) { dict_set(d, key, numobj(K_UINT64, 0, port, 0, 0)); }
unsigned xpc_dictionary_copy_mach_send(xpc_object_t d, const char *key) {
    xpc_object_t v = dict_get(d, key); return v && v->kind == K_UINT64 ? (unsigned)v->u64 : 0;
}
xpc_object_t xpc_dictionary_get_remote_connection(xpc_object_t d) { (void)d; return 0; }
xpc_object_t xpc_dictionary_get_date(xpc_object_t d, const char *key) { (void)d; (void)key; return 0; }

/* ============================================================== arrays */
xpc_object_t xpc_array_create(xpc_object_t *objs, unsigned long n) {
    xpc_object_t a = newobj(K_ARRAY);
    for (unsigned long i = 0; i < n; i++) arr_add(a, objs ? objs[i] : 0);
    return a;
}
xpc_object_t xpc_array_create_empty(void) { return newobj(K_ARRAY); }
void xpc_array_append_value(xpc_object_t a, xpc_object_t v) { arr_add(a, v); }
unsigned long xpc_array_get_count(xpc_object_t a) { return a && a->kind == K_ARRAY ? a->icount : 0; }
xpc_object_t xpc_array_get_value(xpc_object_t a, unsigned long i) {
    return a && a->kind == K_ARRAY && i < a->icount ? a->items[i] : 0;
}
xpc_object_t xpc_array_get_array(xpc_object_t a, unsigned long i) {
    xpc_object_t v = xpc_array_get_value(a, i); return v && v->kind == K_ARRAY ? v : 0;
}
const char *xpc_array_get_string(xpc_object_t a, unsigned long i) {
    xpc_object_t v = xpc_array_get_value(a, i); return v && v->kind == K_STRING ? v->str : 0;
}
int xpc_array_get_bool(xpc_object_t a, unsigned long i) {
    xpc_object_t v = xpc_array_get_value(a, i); return v && v->kind == K_BOOL ? v->b : 0;
}
long long xpc_array_get_int64(xpc_object_t a, unsigned long i) {
    xpc_object_t v = xpc_array_get_value(a, i); return v && v->kind == K_INT64 ? v->i64 : 0;
}
unsigned long long xpc_array_get_uint64(xpc_object_t a, unsigned long i) {
    xpc_object_t v = xpc_array_get_value(a, i); return v && v->kind == K_UINT64 ? v->u64 : 0;
}
double xpc_array_get_double(xpc_object_t a, unsigned long i) {
    xpc_object_t v = xpc_array_get_value(a, i); return v && v->kind == K_DOUBLE ? v->dbl : 0.0;
}
void xpc_array_set_string(xpc_object_t a, unsigned long i, const char *s) {
    if (!a || a->kind != K_ARRAY) return;
    xpc_object_t v = strobj(s);
    if (i < a->icount) a->items[i] = v; else arr_add(a, v);
}
void xpc_array_apply(xpc_object_t a, void *applier) {
    if (!a || a->kind != K_ARRAY) return;
    for (unsigned i = 0; i < a->icount; i++) {
        /* stop when the applier returns false */
        if (applier && !((unsigned char (*)(void *, unsigned long, void *))((struct block_layout *)applier)->invoke)(applier, i, a->items[i]))
            return;
    }
}

/* ============================================================== scalars & data */
xpc_object_t xpc_bool_create(int b) { return numobj(K_BOOL, 0, 0, 0, b != 0); }
int xpc_bool_get_value(xpc_object_t o) { return o && o->kind == K_BOOL ? o->b : 0; }
xpc_object_t xpc_int64_create(long long v) { return numobj(K_INT64, v, 0, 0, 0); }
long long xpc_int64_get_value(xpc_object_t o) { return o && o->kind == K_INT64 ? o->i64 : 0; }
xpc_object_t xpc_uint64_create(unsigned long long v) { return numobj(K_UINT64, 0, v, 0, 0); }
unsigned long long xpc_uint64_get_value(xpc_object_t o) { return o && o->kind == K_UINT64 ? o->u64 : 0; }
xpc_object_t xpc_double_create(double v) { return numobj(K_DOUBLE, 0, 0, v, 0); }
double xpc_double_get_value(xpc_object_t o) { return o && o->kind == K_DOUBLE ? o->dbl : 0.0; }
xpc_object_t xpc_string_create(const char *s) { return strobj(s); }
const char *xpc_string_get_string_ptr(xpc_object_t o) { return o && o->kind == K_STRING ? o->str : 0; }
xpc_object_t xpc_data_create(const void *bytes, unsigned long len) {
    xpc_object_t o = newobj(K_DATA);
    if (o) { o->bytes = bytes; o->len = len; }
    return o;
}
xpc_object_t xpc_data_create_with_dispatch_data(void *dd) { (void)dd; return newobj(K_DATA); }
const void *xpc_data_get_bytes_ptr(xpc_object_t o) { return o && o->kind == K_DATA ? o->bytes : 0; }
unsigned long xpc_data_get_length(xpc_object_t o) { return o && o->kind == K_DATA ? o->len : 0; }

/* ============================================================== activities (never run) */
void xpc_activity_register(const char *id, xpc_object_t criteria, void *handler) { (void)id; (void)criteria; (void)handler; }
xpc_object_t xpc_activity_copy_criteria(xpc_object_t a) { (void)a; return 0; }
void xpc_activity_set_criteria(xpc_object_t a, xpc_object_t c) { (void)a; (void)c; }
long xpc_activity_get_state(xpc_object_t a) { (void)a; return 0; }
void xpc_activity_set_state(xpc_object_t a, long s) { (void)a; (void)s; }
int xpc_activity_should_defer(xpc_object_t a) { (void)a; return 0; }

/* ============================================================== misc */
xpc_object_t xpc_copy_bootstrap(void) { return newobj(K_DICT); }
char *xpc_copy_description(xpc_object_t o) { (void)o; return 0; }
xpc_object_t xpc_copy_entitlement_for_self(const char *name) { (void)name; return 0; }
int xpc_shmem_map(xpc_object_t o, void **region) { (void)o; if (region) *region = 0; return 0; }
void xpc_transaction_begin(void) {}
void xpc_transaction_end(void) {}
int xpc_main(void *handler) {
    /* a real xpc_main runs the run loop forever; hand over one connection and return */
    invoke_block1(handler, newobj(K_CONN));
    return 0;
}
