const __root = @This();
pub const __builtin = @import("std").zig.c_translation.builtins;
pub const __helpers = @import("std").zig.c_translation.helpers;

pub const ptrdiff_t = c_long;
pub const wchar_t = c_int;
pub const max_align_t = extern struct {
    __aro_max_align_ll: c_longlong = 0,
    __aro_max_align_ld: c_longdouble = 0,
};
pub const div_t = extern struct {
    quot: c_int = 0,
    rem: c_int = 0,
};
pub const ldiv_t = extern struct {
    quot: c_long = 0,
    rem: c_long = 0,
};
pub const lldiv_t = extern struct {
    quot: c_longlong = 0,
    rem: c_longlong = 0,
};
pub extern fn __ctype_get_mb_cur_max() usize;
pub extern fn atof(__nptr: [*c]const u8) f64;
pub extern fn atoi(__nptr: [*c]const u8) c_int;
pub extern fn atol(__nptr: [*c]const u8) c_long;
pub extern fn atoll(__nptr: [*c]const u8) c_longlong;
pub extern fn strtod(noalias __nptr: [*c]const u8, noalias __endptr: [*c][*c]u8) f64;
pub extern fn strtof(noalias __nptr: [*c]const u8, noalias __endptr: [*c][*c]u8) f32;
pub extern fn strtold(noalias __nptr: [*c]const u8, noalias __endptr: [*c][*c]u8) c_longdouble;
pub extern fn strtol(noalias __nptr: [*c]const u8, noalias __endptr: [*c][*c]u8, __base: c_int) c_long;
pub extern fn strtoul(noalias __nptr: [*c]const u8, noalias __endptr: [*c][*c]u8, __base: c_int) c_ulong;
pub extern fn strtoq(noalias __nptr: [*c]const u8, noalias __endptr: [*c][*c]u8, __base: c_int) c_longlong;
pub extern fn strtouq(noalias __nptr: [*c]const u8, noalias __endptr: [*c][*c]u8, __base: c_int) c_ulonglong;
pub extern fn strtoll(noalias __nptr: [*c]const u8, noalias __endptr: [*c][*c]u8, __base: c_int) c_longlong;
pub extern fn strtoull(noalias __nptr: [*c]const u8, noalias __endptr: [*c][*c]u8, __base: c_int) c_ulonglong;
pub extern fn l64a(__n: c_long) [*c]u8;
pub extern fn a64l(__s: [*c]const u8) c_long;
pub const __u_char = u8;
pub const __u_short = c_ushort;
pub const __u_int = c_uint;
pub const __u_long = c_ulong;
pub const __int8_t = i8;
pub const __uint8_t = u8;
pub const __int16_t = c_short;
pub const __uint16_t = c_ushort;
pub const __int32_t = c_int;
pub const __uint32_t = c_uint;
pub const __int64_t = c_long;
pub const __uint64_t = c_ulong;
pub const __int_least8_t = __int8_t;
pub const __uint_least8_t = __uint8_t;
pub const __int_least16_t = __int16_t;
pub const __uint_least16_t = __uint16_t;
pub const __int_least32_t = __int32_t;
pub const __uint_least32_t = __uint32_t;
pub const __int_least64_t = __int64_t;
pub const __uint_least64_t = __uint64_t;
pub const __quad_t = c_long;
pub const __u_quad_t = c_ulong;
pub const __intmax_t = c_long;
pub const __uintmax_t = c_ulong;
pub const __dev_t = c_ulong;
pub const __uid_t = c_uint;
pub const __gid_t = c_uint;
pub const __ino_t = c_ulong;
pub const __ino64_t = c_ulong;
pub const __mode_t = c_uint;
pub const __nlink_t = c_ulong;
pub const __off_t = c_long;
pub const __off64_t = c_long;
pub const __pid_t = c_int;
pub const __fsid_t = extern struct {
    __val: [2]c_int = @import("std").mem.zeroes([2]c_int),
};
pub const __clock_t = c_long;
pub const __rlim_t = c_ulong;
pub const __rlim64_t = c_ulong;
pub const __id_t = c_uint;
pub const __time_t = c_long;
pub const __useconds_t = c_uint;
pub const __suseconds_t = c_long;
pub const __suseconds64_t = c_long;
pub const __daddr_t = c_int;
pub const __key_t = c_int;
pub const __clockid_t = c_int;
pub const __timer_t = ?*anyopaque;
pub const __blksize_t = c_long;
pub const __blkcnt_t = c_long;
pub const __blkcnt64_t = c_long;
pub const __fsblkcnt_t = c_ulong;
pub const __fsblkcnt64_t = c_ulong;
pub const __fsfilcnt_t = c_ulong;
pub const __fsfilcnt64_t = c_ulong;
pub const __fsword_t = c_long;
pub const __ssize_t = c_long;
pub const __syscall_slong_t = c_long;
pub const __syscall_ulong_t = c_ulong;
pub const __loff_t = __off64_t;
pub const __caddr_t = [*c]u8;
pub const __intptr_t = c_long;
pub const __socklen_t = c_uint;
pub const __sig_atomic_t = c_int;
pub const u_char = __u_char;
pub const u_short = __u_short;
pub const u_int = __u_int;
pub const u_long = __u_long;
pub const quad_t = __quad_t;
pub const u_quad_t = __u_quad_t;
pub const fsid_t = __fsid_t;
pub const loff_t = __loff_t;
pub const ino_t = __ino_t;
pub const dev_t = __dev_t;
pub const gid_t = __gid_t;
pub const mode_t = __mode_t;
pub const nlink_t = __nlink_t;
pub const uid_t = __uid_t;
pub const off_t = __off_t;
pub const pid_t = __pid_t;
pub const id_t = __id_t;
pub const daddr_t = __daddr_t;
pub const caddr_t = __caddr_t;
pub const key_t = __key_t;
pub const clock_t = __clock_t;
pub const clockid_t = __clockid_t;
pub const time_t = __time_t;
pub const timer_t = __timer_t;
pub const ulong = c_ulong;
pub const ushort = c_ushort;
pub const uint = c_uint;
pub const u_int8_t = __uint8_t;
pub const u_int16_t = __uint16_t;
pub const u_int32_t = __uint32_t;
pub const u_int64_t = __uint64_t;
pub const register_t = c_int;
pub fn __bswap_16(arg___bsx: __uint16_t) callconv(.c) __uint16_t {
    var __bsx = arg___bsx;
    _ = &__bsx;
    return @byteSwap(@as(__uint16_t, __bsx));
}
pub fn __bswap_32(arg___bsx: __uint32_t) callconv(.c) __uint32_t {
    var __bsx = arg___bsx;
    _ = &__bsx;
    return @bitCast(@as(c_int, @byteSwap(@as(c_int, @bitCast(@as(c_uint, @truncate(__bsx)))))));
}
pub fn __bswap_64(arg___bsx: __uint64_t) callconv(.c) __uint64_t {
    var __bsx = arg___bsx;
    _ = &__bsx;
    return @bitCast(@as(c_long, @byteSwap(@as(c_long, @bitCast(@as(c_ulong, @truncate(__bsx)))))));
}
pub fn __uint16_identity(arg___x: __uint16_t) callconv(.c) __uint16_t {
    var __x = arg___x;
    _ = &__x;
    return __x;
}
pub fn __uint32_identity(arg___x: __uint32_t) callconv(.c) __uint32_t {
    var __x = arg___x;
    _ = &__x;
    return __x;
}
pub fn __uint64_identity(arg___x: __uint64_t) callconv(.c) __uint64_t {
    var __x = arg___x;
    _ = &__x;
    return __x;
}
pub const __sigset_t = extern struct {
    __val: [16]c_ulong = @import("std").mem.zeroes([16]c_ulong),
};
pub const sigset_t = __sigset_t;
pub const struct_timeval = extern struct {
    tv_sec: __time_t = 0,
    tv_usec: __suseconds_t = 0,
};
pub const struct_timespec = extern struct {
    tv_sec: __time_t = 0,
    tv_nsec: __syscall_slong_t = 0,
};
pub const suseconds_t = __suseconds_t;
pub const __fd_mask = c_long;
pub const fd_set = extern struct {
    __fds_bits: [16]__fd_mask = @import("std").mem.zeroes([16]__fd_mask),
};
pub const fd_mask = __fd_mask;
pub extern fn select(__nfds: c_int, noalias __readfds: [*c]fd_set, noalias __writefds: [*c]fd_set, noalias __exceptfds: [*c]fd_set, noalias __timeout: [*c]struct_timeval) c_int;
pub extern fn pselect(__nfds: c_int, noalias __readfds: [*c]fd_set, noalias __writefds: [*c]fd_set, noalias __exceptfds: [*c]fd_set, noalias __timeout: [*c]const struct_timespec, noalias __sigmask: [*c]const __sigset_t) c_int;
pub const blksize_t = __blksize_t;
pub const blkcnt_t = __blkcnt_t;
pub const fsblkcnt_t = __fsblkcnt_t;
pub const fsfilcnt_t = __fsfilcnt_t;
const struct_unnamed_1 = extern struct {
    __low: c_uint = 0,
    __high: c_uint = 0,
};
pub const __atomic_wide_counter = extern union {
    __value64: c_ulonglong,
    __value32: struct_unnamed_1,
};
pub const struct___pthread_internal_list = extern struct {
    __prev: [*c]struct___pthread_internal_list = null,
    __next: [*c]struct___pthread_internal_list = null,
};
pub const __pthread_list_t = struct___pthread_internal_list;
pub const struct___pthread_internal_slist = extern struct {
    __next: [*c]struct___pthread_internal_slist = null,
};
pub const __pthread_slist_t = struct___pthread_internal_slist;
pub const struct___pthread_mutex_s = extern struct {
    __lock: c_int = 0,
    __count: c_uint = 0,
    __owner: c_int = 0,
    __nusers: c_uint = 0,
    __kind: c_int = 0,
    __spins: c_short = 0,
    __unused: c_short = 0,
    __list: __pthread_list_t = @import("std").mem.zeroes(__pthread_list_t),
};
pub const struct___pthread_rwlock_arch_t = extern struct {
    __readers: c_uint = 0,
    __writers: c_uint = 0,
    __wrphase_futex: c_uint = 0,
    __writers_futex: c_uint = 0,
    __pad3: c_uint = 0,
    __pad4: c_uint = 0,
    __cur_writer: c_int = 0,
    __shared: c_int = 0,
    __pad1: c_ulong = 0,
    __pad2: c_ulong = 0,
    __flags: c_uint = 0,
};
pub const struct___pthread_cond_s = extern struct {
    __wseq: __atomic_wide_counter = @import("std").mem.zeroes(__atomic_wide_counter),
    __g1_start: __atomic_wide_counter = @import("std").mem.zeroes(__atomic_wide_counter),
    __g_size: [2]c_uint = @import("std").mem.zeroes([2]c_uint),
    __g1_orig_size: c_uint = 0,
    __wrefs: c_uint = 0,
    __g_signals: [2]c_uint = @import("std").mem.zeroes([2]c_uint),
    __unused_initialized_1: c_uint = 0,
    __unused_initialized_2: c_uint = 0,
};
pub const __tss_t = c_uint;
pub const __thrd_t = c_ulong;
pub const __once_flag = extern struct {
    __data: c_int = 0,
};
pub const pthread_t = c_ulong;
pub const pthread_mutexattr_t = extern union {
    __size: [4]u8,
    __align: c_int,
};
pub const pthread_condattr_t = extern union {
    __size: [4]u8,
    __align: c_int,
};
pub const pthread_key_t = c_uint;
pub const pthread_once_t = c_int;
pub const union_pthread_attr_t = extern union {
    __size: [56]u8,
    __align: c_long,
};
pub const pthread_attr_t = union_pthread_attr_t;
pub const pthread_mutex_t = extern union {
    __data: struct___pthread_mutex_s,
    __size: [40]u8,
    __align: c_long,
};
pub const pthread_cond_t = extern union {
    __data: struct___pthread_cond_s,
    __size: [48]u8,
    __align: c_longlong,
};
pub const pthread_rwlock_t = extern union {
    __data: struct___pthread_rwlock_arch_t,
    __size: [56]u8,
    __align: c_long,
};
pub const pthread_rwlockattr_t = extern union {
    __size: [8]u8,
    __align: c_long,
};
pub const pthread_spinlock_t = c_int;
pub const pthread_barrier_t = extern union {
    __size: [32]u8,
    __align: c_long,
};
pub const pthread_barrierattr_t = extern union {
    __size: [4]u8,
    __align: c_int,
};
pub extern fn random() c_long;
pub extern fn srandom(__seed: c_uint) void;
pub extern fn initstate(__seed: c_uint, __statebuf: [*c]u8, __statelen: usize) [*c]u8;
pub extern fn setstate(__statebuf: [*c]u8) [*c]u8;
pub const struct_random_data = extern struct {
    fptr: [*c]i32 = null,
    rptr: [*c]i32 = null,
    state: [*c]i32 = null,
    rand_type: c_int = 0,
    rand_deg: c_int = 0,
    rand_sep: c_int = 0,
    end_ptr: [*c]i32 = null,
    pub const random_r = __root.random_r;
    pub const r = __root.random_r;
};
pub extern fn random_r(noalias __buf: [*c]struct_random_data, noalias __result: [*c]i32) c_int;
pub extern fn srandom_r(__seed: c_uint, __buf: [*c]struct_random_data) c_int;
pub extern fn initstate_r(__seed: c_uint, noalias __statebuf: [*c]u8, __statelen: usize, noalias __buf: [*c]struct_random_data) c_int;
pub extern fn setstate_r(noalias __statebuf: [*c]u8, noalias __buf: [*c]struct_random_data) c_int;
pub extern fn rand() c_int;
pub extern fn srand(__seed: c_uint) void;
pub extern fn rand_r(__seed: [*c]c_uint) c_int;
pub extern fn drand48() f64;
pub extern fn erand48(__xsubi: [*c]c_ushort) f64;
pub extern fn lrand48() c_long;
pub extern fn nrand48(__xsubi: [*c]c_ushort) c_long;
pub extern fn mrand48() c_long;
pub extern fn jrand48(__xsubi: [*c]c_ushort) c_long;
pub extern fn srand48(__seedval: c_long) void;
pub extern fn seed48(__seed16v: [*c]c_ushort) [*c]c_ushort;
pub extern fn lcong48(__param: [*c]c_ushort) void;
pub const struct_drand48_data = extern struct {
    __x: [3]c_ushort = @import("std").mem.zeroes([3]c_ushort),
    __old_x: [3]c_ushort = @import("std").mem.zeroes([3]c_ushort),
    __c: c_ushort = 0,
    __init: c_ushort = 0,
    __a: c_ulonglong = 0,
    pub const drand48_r = __root.drand48_r;
    pub const lrand48_r = __root.lrand48_r;
    pub const mrand48_r = __root.mrand48_r;
    pub const r = __root.drand48_r;
};
pub extern fn drand48_r(noalias __buffer: [*c]struct_drand48_data, noalias __result: [*c]f64) c_int;
pub extern fn erand48_r(__xsubi: [*c]c_ushort, noalias __buffer: [*c]struct_drand48_data, noalias __result: [*c]f64) c_int;
pub extern fn lrand48_r(noalias __buffer: [*c]struct_drand48_data, noalias __result: [*c]c_long) c_int;
pub extern fn nrand48_r(__xsubi: [*c]c_ushort, noalias __buffer: [*c]struct_drand48_data, noalias __result: [*c]c_long) c_int;
pub extern fn mrand48_r(noalias __buffer: [*c]struct_drand48_data, noalias __result: [*c]c_long) c_int;
pub extern fn jrand48_r(__xsubi: [*c]c_ushort, noalias __buffer: [*c]struct_drand48_data, noalias __result: [*c]c_long) c_int;
pub extern fn srand48_r(__seedval: c_long, __buffer: [*c]struct_drand48_data) c_int;
pub extern fn seed48_r(__seed16v: [*c]c_ushort, __buffer: [*c]struct_drand48_data) c_int;
pub extern fn lcong48_r(__param: [*c]c_ushort, __buffer: [*c]struct_drand48_data) c_int;
pub extern fn arc4random() __uint32_t;
pub extern fn arc4random_buf(__buf: ?*anyopaque, __size: usize) void;
pub extern fn arc4random_uniform(__upper_bound: __uint32_t) __uint32_t;
pub extern fn malloc(__size: usize) ?*anyopaque;
pub extern fn calloc(__nmemb: usize, __size: usize) ?*anyopaque;
pub extern fn realloc(__ptr: ?*anyopaque, __size: usize) ?*anyopaque;
pub extern fn free(__ptr: ?*anyopaque) void;
pub extern fn reallocarray(__ptr: ?*anyopaque, __nmemb: usize, __size: usize) ?*anyopaque;
pub extern fn alloca(__size: usize) ?*anyopaque;
pub extern fn valloc(__size: usize) ?*anyopaque;
pub extern fn posix_memalign(__memptr: [*c]?*anyopaque, __alignment: usize, __size: usize) c_int;
pub extern fn aligned_alloc(__alignment: usize, __size: usize) ?*anyopaque;
pub extern fn abort() noreturn;
pub extern fn atexit(__func: ?*const fn () callconv(.c) void) c_int;
pub extern fn at_quick_exit(__func: ?*const fn () callconv(.c) void) c_int;
pub extern fn on_exit(__func: ?*const fn (__status: c_int, __arg: ?*anyopaque) callconv(.c) void, __arg: ?*anyopaque) c_int;
pub extern fn exit(__status: c_int) noreturn;
pub extern fn quick_exit(__status: c_int) noreturn;
pub extern fn _Exit(__status: c_int) noreturn;
pub extern fn getenv(__name: [*c]const u8) [*c]u8;
pub extern fn putenv(__string: [*c]u8) c_int;
pub extern fn setenv(__name: [*c]const u8, __value: [*c]const u8, __replace: c_int) c_int;
pub extern fn unsetenv(__name: [*c]const u8) c_int;
pub extern fn clearenv() c_int;
pub extern fn mktemp(__template: [*c]u8) [*c]u8;
pub extern fn mkstemp(__template: [*c]u8) c_int;
pub extern fn mkstemps(__template: [*c]u8, __suffixlen: c_int) c_int;
pub extern fn mkdtemp(__template: [*c]u8) [*c]u8;
pub extern fn system(__command: [*c]const u8) c_int;
pub extern fn realpath(noalias __name: [*c]const u8, noalias __resolved: [*c]u8) [*c]u8;
pub const __compar_fn_t = ?*const fn (?*const anyopaque, ?*const anyopaque) callconv(.c) c_int;
pub extern fn bsearch(__key: ?*const anyopaque, __base: ?*const anyopaque, __nmemb: usize, __size: usize, __compar: __compar_fn_t) ?*anyopaque;
pub extern fn qsort(__base: ?*anyopaque, __nmemb: usize, __size: usize, __compar: __compar_fn_t) void;
pub extern fn abs(__x: c_int) c_int;
pub extern fn labs(__x: c_long) c_long;
pub extern fn llabs(__x: c_longlong) c_longlong;
pub extern fn div(__numer: c_int, __denom: c_int) div_t;
pub extern fn ldiv(__numer: c_long, __denom: c_long) ldiv_t;
pub extern fn lldiv(__numer: c_longlong, __denom: c_longlong) lldiv_t;
pub extern fn ecvt(__value: f64, __ndigit: c_int, noalias __decpt: [*c]c_int, noalias __sign: [*c]c_int) [*c]u8;
pub extern fn fcvt(__value: f64, __ndigit: c_int, noalias __decpt: [*c]c_int, noalias __sign: [*c]c_int) [*c]u8;
pub extern fn gcvt(__value: f64, __ndigit: c_int, __buf: [*c]u8) [*c]u8;
pub extern fn qecvt(__value: c_longdouble, __ndigit: c_int, noalias __decpt: [*c]c_int, noalias __sign: [*c]c_int) [*c]u8;
pub extern fn qfcvt(__value: c_longdouble, __ndigit: c_int, noalias __decpt: [*c]c_int, noalias __sign: [*c]c_int) [*c]u8;
pub extern fn qgcvt(__value: c_longdouble, __ndigit: c_int, __buf: [*c]u8) [*c]u8;
pub extern fn ecvt_r(__value: f64, __ndigit: c_int, noalias __decpt: [*c]c_int, noalias __sign: [*c]c_int, noalias __buf: [*c]u8, __len: usize) c_int;
pub extern fn fcvt_r(__value: f64, __ndigit: c_int, noalias __decpt: [*c]c_int, noalias __sign: [*c]c_int, noalias __buf: [*c]u8, __len: usize) c_int;
pub extern fn qecvt_r(__value: c_longdouble, __ndigit: c_int, noalias __decpt: [*c]c_int, noalias __sign: [*c]c_int, noalias __buf: [*c]u8, __len: usize) c_int;
pub extern fn qfcvt_r(__value: c_longdouble, __ndigit: c_int, noalias __decpt: [*c]c_int, noalias __sign: [*c]c_int, noalias __buf: [*c]u8, __len: usize) c_int;
pub extern fn mblen(__s: [*c]const u8, __n: usize) c_int;
pub extern fn mbtowc(noalias __pwc: [*c]wchar_t, noalias __s: [*c]const u8, __n: usize) c_int;
pub extern fn wctomb(__s: [*c]u8, __wchar: wchar_t) c_int;
pub extern fn mbstowcs(noalias __pwcs: [*c]wchar_t, noalias __s: [*c]const u8, __n: usize) usize;
pub extern fn wcstombs(noalias __s: [*c]u8, noalias __pwcs: [*c]const wchar_t, __n: usize) usize;
pub extern fn rpmatch(__response: [*c]const u8) c_int;
pub extern fn getsubopt(noalias __optionp: [*c][*c]u8, noalias __tokens: [*c]const [*c]u8, noalias __valuep: [*c][*c]u8) c_int;
pub extern fn getloadavg(__loadavg: [*c]f64, __nelem: c_int) c_int;
pub const int_least8_t = __int_least8_t;
pub const int_least16_t = __int_least16_t;
pub const int_least32_t = __int_least32_t;
pub const int_least64_t = __int_least64_t;
pub const uint_least8_t = __uint_least8_t;
pub const uint_least16_t = __uint_least16_t;
pub const uint_least32_t = __uint_least32_t;
pub const uint_least64_t = __uint_least64_t;
pub const int_fast8_t = i8;
pub const int_fast16_t = c_long;
pub const int_fast32_t = c_long;
pub const int_fast64_t = c_long;
pub const uint_fast8_t = u8;
pub const uint_fast16_t = c_ulong;
pub const uint_fast32_t = c_ulong;
pub const uint_fast64_t = c_ulong;
pub const intmax_t = __intmax_t;
pub const uintmax_t = __uintmax_t;
pub const JPC_Real = f32;
pub const JPC_MAX_PHYSICS_JOBS: c_int = 2048;
pub const JPC_MAX_PHYSICS_BARRIERS: c_int = 8;
const enum_unnamed_2 = c_uint;
pub const JPC_PhysicsUpdateError = u8;
pub const JPC_PHYSICS_UPDATE_NO_ERROR: c_int = 0;
pub const JPC_PHYSICS_UPDATE_MANIFOLD_CACHE_FULL: c_int = 1;
pub const JPC_PHYSICS_UPDATE_BODY_PAIR_CACHE_FULL: c_int = 2;
pub const JPC_PHYSICS_UPDATE_CONTACT_CONSTRAINTS_FULL: c_int = 4;
const enum_unnamed_3 = c_uint;
pub const JPC_ShapeType = u8;
pub const JPC_SHAPE_TYPE_CONVEX: c_int = 0;
pub const JPC_SHAPE_TYPE_COMPOUND: c_int = 1;
pub const JPC_SHAPE_TYPE_DECORATED: c_int = 2;
pub const JPC_SHAPE_TYPE_MESH: c_int = 3;
pub const JPC_SHAPE_TYPE_HEIGHT_FIELD: c_int = 4;
pub const JPC_SHAPE_TYPE_SOFT_BODY: c_int = 5;
pub const JPC_SHAPE_TYPE_USER1: c_int = 6;
pub const JPC_SHAPE_TYPE_USER2: c_int = 7;
pub const JPC_SHAPE_TYPE_USER3: c_int = 8;
pub const JPC_SHAPE_TYPE_USER4: c_int = 9;
const enum_unnamed_4 = c_uint;
pub const JPC_ShapeSubType = u8;
pub const JPC_SHAPE_SUB_TYPE_SPHERE: c_int = 0;
pub const JPC_SHAPE_SUB_TYPE_BOX: c_int = 1;
pub const JPC_SHAPE_SUB_TYPE_TRIANGLE: c_int = 2;
pub const JPC_SHAPE_SUB_TYPE_CAPSULE: c_int = 3;
pub const JPC_SHAPE_SUB_TYPE_TAPERED_CAPSULE: c_int = 4;
pub const JPC_SHAPE_SUB_TYPE_CYLINDER: c_int = 5;
pub const JPC_SHAPE_SUB_TYPE_CONVEX_HULL: c_int = 6;
pub const JPC_SHAPE_SUB_TYPE_STATIC_COMPOUND: c_int = 7;
pub const JPC_SHAPE_SUB_TYPE_MUTABLE_COMPOUND: c_int = 8;
pub const JPC_SHAPE_SUB_TYPE_ROTATED_TRANSLATED: c_int = 9;
pub const JPC_SHAPE_SUB_TYPE_SCALED: c_int = 10;
pub const JPC_SHAPE_SUB_TYPE_OFFSET_CENTER_OF_MASS: c_int = 11;
pub const JPC_SHAPE_SUB_TYPE_MESH: c_int = 12;
pub const JPC_SHAPE_SUB_TYPE_HEIGHT_FIELD: c_int = 13;
pub const JPC_SHAPE_SUB_TYPE_SOFT_BODY: c_int = 14;
pub const JPC_SHAPE_SUB_TYPE_USER1: c_int = 15;
pub const JPC_SHAPE_SUB_TYPE_USER2: c_int = 16;
pub const JPC_SHAPE_SUB_TYPE_USER3: c_int = 17;
pub const JPC_SHAPE_SUB_TYPE_USER4: c_int = 18;
pub const JPC_SHAPE_SUB_TYPE_USER5: c_int = 19;
pub const JPC_SHAPE_SUB_TYPE_USER6: c_int = 20;
pub const JPC_SHAPE_SUB_TYPE_USER7: c_int = 21;
pub const JPC_SHAPE_SUB_TYPE_USER8: c_int = 22;
pub const JPC_SHAPE_SUB_TYPE_USER_CONVEX1: c_int = 23;
pub const JPC_SHAPE_SUB_TYPE_USER_CONVEX2: c_int = 24;
pub const JPC_SHAPE_SUB_TYPE_USER_CONVEX3: c_int = 25;
pub const JPC_SHAPE_SUB_TYPE_USER_CONVEX4: c_int = 26;
pub const JPC_SHAPE_SUB_TYPE_USER_CONVEX5: c_int = 27;
pub const JPC_SHAPE_SUB_TYPE_USER_CONVEX6: c_int = 28;
pub const JPC_SHAPE_SUB_TYPE_USER_CONVEX7: c_int = 29;
pub const JPC_SHAPE_SUB_TYPE_USER_CONVEX8: c_int = 30;
const enum_unnamed_5 = c_uint;
pub const JPC_CONSTRAINT_TYPE_CONSTRAINT: c_int = 0;
pub const JPC_CONSTRAINT_TYPE_TWO_BODY_CONSTRAINT: c_int = 1;
pub const _JPC_CONSTRAINT_TYPE_FORCEU32: c_int = 2147483647;
pub const enum_JPC_ConstraintType = c_uint;
pub const JPC_ConstraintType = enum_JPC_ConstraintType;
pub const JPC_CONSTRAINT_SUB_TYPE_FIXED: c_int = 0;
pub const JPC_CONSTRAINT_SUB_TYPE_POINT: c_int = 1;
pub const JPC_CONSTRAINT_SUB_TYPE_HINGE: c_int = 2;
pub const JPC_CONSTRAINT_SUB_TYPE_SLIDER: c_int = 3;
pub const JPC_CONSTRAINT_SUB_TYPE_DISTANCE: c_int = 4;
pub const JPC_CONSTRAINT_SUB_TYPE_CONE: c_int = 5;
pub const JPC_CONSTRAINT_SUB_TYPE_SWING_TWIST: c_int = 6;
pub const JPC_CONSTRAINT_SUB_TYPE_SIX_DOF: c_int = 7;
pub const JPC_CONSTRAINT_SUB_TYPE_PATH: c_int = 8;
pub const JPC_CONSTRAINT_SUB_TYPE_VEHICLE: c_int = 9;
pub const JPC_CONSTRAINT_SUB_TYPE_RACK_AND_PINION: c_int = 10;
pub const JPC_CONSTRAINT_SUB_TYPE_GEAR: c_int = 11;
pub const JPC_CONSTRAINT_SUB_TYPE_PULLEY: c_int = 12;
pub const JPC_CONSTRAINT_SUB_TYPE_USER1: c_int = 13;
pub const JPC_CONSTRAINT_SUB_TYPE_USER2: c_int = 14;
pub const JPC_CONSTRAINT_SUB_TYPE_USER3: c_int = 15;
pub const JPC_CONSTRAINT_SUB_TYPE_USER4: c_int = 16;
pub const _JPC_CONSTRAINT_SUB_TYPE_FORCEU32: c_int = 2147483647;
pub const enum_JPC_ConstraintSubType = c_uint;
pub const JPC_ConstraintSubType = enum_JPC_ConstraintSubType;
pub const JPC_CONSTRAINT_SPACE_LOCAL_TO_BODY_COM: c_int = 0;
pub const JPC_CONSTRAINT_SPACE_WORLD_SPACE: c_int = 1;
pub const _JPC_CONSTRAINT_SPACE_FORCEU32: c_int = 2147483647;
pub const enum_JPC_ConstraintSpace = c_uint;
pub const JPC_ConstraintSpace = enum_JPC_ConstraintSpace;
pub const JPC_MotionType = u8;
pub const JPC_MOTION_TYPE_STATIC: c_int = 0;
pub const JPC_MOTION_TYPE_KINEMATIC: c_int = 1;
pub const JPC_MOTION_TYPE_DYNAMIC: c_int = 2;
const enum_unnamed_6 = c_uint;
pub const JPC_MotionQuality = u8;
pub const JPC_MOTION_QUALITY_DISCRETE: c_int = 0;
pub const JPC_MOTION_QUALITY_LINEAR_CAST: c_int = 1;
const enum_unnamed_7 = c_uint;
pub const JPC_AllowedDOFs = u8;
pub const JPC_ALLOWED_DOFS_NONE: c_int = 0;
pub const JPC_ALLOWED_DOFS_ALL: c_int = 63;
pub const JPC_ALLOWED_DOFS_TRANSLATION_X: c_int = 1;
pub const JPC_ALLOWED_DOFS_TRANSLATION_Y: c_int = 2;
pub const JPC_ALLOWED_DOFS_TRANSLATION_Z: c_int = 4;
pub const JPC_ALLOWED_DOFS_ROTATION_X: c_int = 8;
pub const JPC_ALLOWED_DOFS_ROTATION_Y: c_int = 16;
pub const JPC_ALLOWED_DOFS_ROTATION_Z: c_int = 32;
const enum_unnamed_8 = c_uint;
pub const JPC_OverrideMassProperties = u8;
pub const JPC_OVERRIDE_MASS_PROPS_CALC_MASS_INERTIA: c_int = 0;
pub const JPC_OVERRIDE_MASS_PROPS_CALC_INERTIA: c_int = 1;
pub const JPC_OVERRIDE_MASS_PROPS_MASS_INERTIA_PROVIDED: c_int = 2;
const enum_unnamed_9 = c_uint;
pub const JPC_CHARACTER_GROUND_STATE_ON_GROUND: c_int = 0;
pub const JPC_CHARACTER_GROUND_STATE_ON_STEEP_GROUND: c_int = 1;
pub const JPC_CHARACTER_GROUND_STATE_NOT_SUPPORTED: c_int = 2;
pub const JPC_CHARACTER_GROUND_STATE_IN_AIR: c_int = 3;
pub const _JPC_CHARACTER_GROUND_FORCEU32: c_int = 2147483647;
pub const enum_JPC_CharacterGroundState = c_uint;
pub const JPC_CharacterGroundState = enum_JPC_CharacterGroundState;
pub const JPC_ACTIVATION_ACTIVATE: c_int = 0;
pub const JPC_ACTIVATION_DONT_ACTIVATE: c_int = 1;
pub const _JPC_ACTIVATION_FORCEU32: c_int = 2147483647;
pub const enum_JPC_Activation = c_uint;
pub const JPC_Activation = enum_JPC_Activation;
pub const JPC_VALIDATE_RESULT_ACCEPT_ALL_CONTACTS: c_int = 0;
pub const JPC_VALIDATE_RESULT_ACCEPT_CONTACT: c_int = 1;
pub const JPC_VALIDATE_RESULT_REJECT_CONTACT: c_int = 2;
pub const JPC_VALIDATE_RESULT_REJECT_ALL_CONTACTS: c_int = 3;
pub const _JPC_VALIDATE_RESULT_FORCEU32: c_int = 2147483647;
pub const enum_JPC_ValidateResult = c_uint;
pub const JPC_ValidateResult = enum_JPC_ValidateResult;
pub const JPC_BackFaceMode = u8;
pub const JPC_BACK_FACE_IGNORE: c_int = 0;
pub const JPC_BACK_FACE_COLLIDE: c_int = 1;
const enum_unnamed_10 = c_uint;
pub const JPC_BodyType = u8;
pub const JPC_BODY_TYPE_RIGID_BODY: c_int = 0;
pub const JPC_BODY_TYPE_SOFT_BODY: c_int = 1;
const enum_unnamed_11 = c_uint;
pub const JPC_ObjectLayer = u16;
pub const JPC_BroadPhaseLayer = u8;
pub const struct_JPC_BodyID = extern struct {
    id: u32 = 0,
    pub const JPC_BodyID_GetIndex = __root.JPC_BodyID_GetIndex;
    pub const JPC_BodyID_GetSequenceNumber = __root.JPC_BodyID_GetSequenceNumber;
    pub const JPC_BodyID_IsInvalid = __root.JPC_BodyID_IsInvalid;
    pub const GetIndex = __root.JPC_BodyID_GetIndex;
    pub const GetSequenceNumber = __root.JPC_BodyID_GetSequenceNumber;
    pub const IsInvalid = __root.JPC_BodyID_IsInvalid;
};
pub const JPC_BodyID = struct_JPC_BodyID;
pub const struct_JPC_SubShapeID = extern struct {
    id: u32 = 0,
};
pub const JPC_SubShapeID = struct_JPC_SubShapeID;
pub const JPC_CollisionGroupID = u32;
pub const JPC_CollisionSubGroupID = u32;
pub const JPC_AllocateFunction = ?*const fn (in_size: usize) callconv(.c) ?*anyopaque;
pub const JPC_ReallocateFunction = ?*const fn (in_block: ?*anyopaque, old_size: usize, new_size: usize) callconv(.c) ?*anyopaque;
pub const JPC_FreeFunction = ?*const fn (in_block: ?*anyopaque) callconv(.c) void;
pub const JPC_AlignedAllocateFunction = ?*const fn (in_size: usize, in_alignment: usize) callconv(.c) ?*anyopaque;
pub const JPC_AlignedFreeFunction = ?*const fn (in_block: ?*anyopaque) callconv(.c) void;
pub const JPC_TraceFunction = ?*const fn (inFMT: [*c]const u8, ...) callconv(.c) void;
pub const JPC_AssertFailedFunction = ?*const fn (in_expression: [*c]const u8, in_message: [*c]const u8, in_file: [*c]const u8, in_line: u32) callconv(.c) bool;
pub const struct_JPC_TempAllocator = opaque {
    pub const JPC_TempAllocator_Destroy = __root.JPC_TempAllocator_Destroy;
    pub const Destroy = __root.JPC_TempAllocator_Destroy;
};
pub const JPC_TempAllocator = struct_JPC_TempAllocator;
pub const struct_JPC_JobSystem = opaque {
    pub const JPC_JobSystem_Destroy = __root.JPC_JobSystem_Destroy;
    pub const Destroy = __root.JPC_JobSystem_Destroy;
};
pub const JPC_JobSystem = struct_JPC_JobSystem;
pub const struct_JPC_BodyInterface = opaque {
    pub const JPC_BodyInterface_CreateBody = __root.JPC_BodyInterface_CreateBody;
    pub const JPC_BodyInterface_CreateBodyWithID = __root.JPC_BodyInterface_CreateBodyWithID;
    pub const JPC_BodyInterface_DestroyBody = __root.JPC_BodyInterface_DestroyBody;
    pub const JPC_BodyInterface_DestroyBodies = __root.JPC_BodyInterface_DestroyBodies;
    pub const JPC_BodyInterface_AddBodiesAbort = __root.JPC_BodyInterface_AddBodiesAbort;
    pub const JPC_BodyInterface_AddBodiesFinalize = __root.JPC_BodyInterface_AddBodiesFinalize;
    pub const JPC_BodyInterface_AddBodiesPrepare = __root.JPC_BodyInterface_AddBodiesPrepare;
    pub const JPC_BodyInterface_AddBody = __root.JPC_BodyInterface_AddBody;
    pub const JPC_BodyInterface_RemoveBody = __root.JPC_BodyInterface_RemoveBody;
    pub const JPC_BodyInterface_RemoveBodies = __root.JPC_BodyInterface_RemoveBodies;
    pub const JPC_BodyInterface_CreateAndAddBody = __root.JPC_BodyInterface_CreateAndAddBody;
    pub const JPC_BodyInterface_IsAdded = __root.JPC_BodyInterface_IsAdded;
    pub const JPC_BodyInterface_SetLinearAndAngularVelocity = __root.JPC_BodyInterface_SetLinearAndAngularVelocity;
    pub const JPC_BodyInterface_GetLinearAndAngularVelocity = __root.JPC_BodyInterface_GetLinearAndAngularVelocity;
    pub const JPC_BodyInterface_SetLinearVelocity = __root.JPC_BodyInterface_SetLinearVelocity;
    pub const JPC_BodyInterface_GetLinearVelocity = __root.JPC_BodyInterface_GetLinearVelocity;
    pub const JPC_BodyInterface_AddLinearVelocity = __root.JPC_BodyInterface_AddLinearVelocity;
    pub const JPC_BodyInterface_AddLinearAndAngularVelocity = __root.JPC_BodyInterface_AddLinearAndAngularVelocity;
    pub const JPC_BodyInterface_SetAngularVelocity = __root.JPC_BodyInterface_SetAngularVelocity;
    pub const JPC_BodyInterface_GetAngularVelocity = __root.JPC_BodyInterface_GetAngularVelocity;
    pub const JPC_BodyInterface_GetPointVelocity = __root.JPC_BodyInterface_GetPointVelocity;
    pub const JPC_BodyInterface_GetPosition = __root.JPC_BodyInterface_GetPosition;
    pub const JPC_BodyInterface_SetPosition = __root.JPC_BodyInterface_SetPosition;
    pub const JPC_BodyInterface_GetCenterOfMassPosition = __root.JPC_BodyInterface_GetCenterOfMassPosition;
    pub const JPC_BodyInterface_GetRotation = __root.JPC_BodyInterface_GetRotation;
    pub const JPC_BodyInterface_SetRotation = __root.JPC_BodyInterface_SetRotation;
    pub const JPC_BodyInterface_ActivateBody = __root.JPC_BodyInterface_ActivateBody;
    pub const JPC_BodyInterface_ActivateBodies = __root.JPC_BodyInterface_ActivateBodies;
    pub const JPC_BodyInterface_DeactivateBody = __root.JPC_BodyInterface_DeactivateBody;
    pub const JPC_BodyInterface_DeactivateBodies = __root.JPC_BodyInterface_DeactivateBodies;
    pub const JPC_BodyInterface_IsActive = __root.JPC_BodyInterface_IsActive;
    pub const JPC_BodyInterface_SetShape = __root.JPC_BodyInterface_SetShape;
    pub const JPC_BodyInterface_SetPositionRotationAndVelocity = __root.JPC_BodyInterface_SetPositionRotationAndVelocity;
    pub const JPC_BodyInterface_AddForce = __root.JPC_BodyInterface_AddForce;
    pub const JPC_BodyInterface_AddForceAtPosition = __root.JPC_BodyInterface_AddForceAtPosition;
    pub const JPC_BodyInterface_AddTorque = __root.JPC_BodyInterface_AddTorque;
    pub const JPC_BodyInterface_AddForceAndTorque = __root.JPC_BodyInterface_AddForceAndTorque;
    pub const JPC_BodyInterface_AddImpulse = __root.JPC_BodyInterface_AddImpulse;
    pub const JPC_BodyInterface_AddImpulseAtPosition = __root.JPC_BodyInterface_AddImpulseAtPosition;
    pub const JPC_BodyInterface_AddAngularImpulse = __root.JPC_BodyInterface_AddAngularImpulse;
    pub const JPC_BodyInterface_GetMotionType = __root.JPC_BodyInterface_GetMotionType;
    pub const JPC_BodyInterface_SetMotionType = __root.JPC_BodyInterface_SetMotionType;
    pub const JPC_BodyInterface_GetObjectLayer = __root.JPC_BodyInterface_GetObjectLayer;
    pub const JPC_BodyInterface_SetObjectLayer = __root.JPC_BodyInterface_SetObjectLayer;
    pub const CreateBody = __root.JPC_BodyInterface_CreateBody;
    pub const CreateBodyWithID = __root.JPC_BodyInterface_CreateBodyWithID;
    pub const DestroyBody = __root.JPC_BodyInterface_DestroyBody;
    pub const DestroyBodies = __root.JPC_BodyInterface_DestroyBodies;
    pub const AddBodiesAbort = __root.JPC_BodyInterface_AddBodiesAbort;
    pub const AddBodiesFinalize = __root.JPC_BodyInterface_AddBodiesFinalize;
    pub const AddBodiesPrepare = __root.JPC_BodyInterface_AddBodiesPrepare;
    pub const AddBody = __root.JPC_BodyInterface_AddBody;
    pub const RemoveBody = __root.JPC_BodyInterface_RemoveBody;
    pub const RemoveBodies = __root.JPC_BodyInterface_RemoveBodies;
    pub const CreateAndAddBody = __root.JPC_BodyInterface_CreateAndAddBody;
    pub const IsAdded = __root.JPC_BodyInterface_IsAdded;
    pub const SetLinearAndAngularVelocity = __root.JPC_BodyInterface_SetLinearAndAngularVelocity;
    pub const GetLinearAndAngularVelocity = __root.JPC_BodyInterface_GetLinearAndAngularVelocity;
    pub const SetLinearVelocity = __root.JPC_BodyInterface_SetLinearVelocity;
    pub const GetLinearVelocity = __root.JPC_BodyInterface_GetLinearVelocity;
    pub const AddLinearVelocity = __root.JPC_BodyInterface_AddLinearVelocity;
    pub const AddLinearAndAngularVelocity = __root.JPC_BodyInterface_AddLinearAndAngularVelocity;
    pub const SetAngularVelocity = __root.JPC_BodyInterface_SetAngularVelocity;
    pub const GetAngularVelocity = __root.JPC_BodyInterface_GetAngularVelocity;
    pub const GetPointVelocity = __root.JPC_BodyInterface_GetPointVelocity;
    pub const GetPosition = __root.JPC_BodyInterface_GetPosition;
    pub const SetPosition = __root.JPC_BodyInterface_SetPosition;
    pub const GetCenterOfMassPosition = __root.JPC_BodyInterface_GetCenterOfMassPosition;
    pub const GetRotation = __root.JPC_BodyInterface_GetRotation;
    pub const SetRotation = __root.JPC_BodyInterface_SetRotation;
    pub const ActivateBody = __root.JPC_BodyInterface_ActivateBody;
    pub const ActivateBodies = __root.JPC_BodyInterface_ActivateBodies;
    pub const DeactivateBody = __root.JPC_BodyInterface_DeactivateBody;
    pub const DeactivateBodies = __root.JPC_BodyInterface_DeactivateBodies;
    pub const IsActive = __root.JPC_BodyInterface_IsActive;
    pub const SetShape = __root.JPC_BodyInterface_SetShape;
    pub const SetPositionRotationAndVelocity = __root.JPC_BodyInterface_SetPositionRotationAndVelocity;
    pub const AddForce = __root.JPC_BodyInterface_AddForce;
    pub const AddForceAtPosition = __root.JPC_BodyInterface_AddForceAtPosition;
    pub const AddTorque = __root.JPC_BodyInterface_AddTorque;
    pub const AddForceAndTorque = __root.JPC_BodyInterface_AddForceAndTorque;
    pub const AddImpulse = __root.JPC_BodyInterface_AddImpulse;
    pub const AddImpulseAtPosition = __root.JPC_BodyInterface_AddImpulseAtPosition;
    pub const AddAngularImpulse = __root.JPC_BodyInterface_AddAngularImpulse;
    pub const GetMotionType = __root.JPC_BodyInterface_GetMotionType;
    pub const SetMotionType = __root.JPC_BodyInterface_SetMotionType;
    pub const GetObjectLayer = __root.JPC_BodyInterface_GetObjectLayer;
    pub const SetObjectLayer = __root.JPC_BodyInterface_SetObjectLayer;
};
pub const JPC_BodyInterface = struct_JPC_BodyInterface;
pub const struct_JPC_BodyInterface_AddState = opaque {};
pub const JPC_BodyInterface_AddState = struct_JPC_BodyInterface_AddState;
pub const struct_JPC_BodyLockInterface = opaque {
    pub const JPC_BodyLockInterface_LockRead = __root.JPC_BodyLockInterface_LockRead;
    pub const JPC_BodyLockInterface_UnlockRead = __root.JPC_BodyLockInterface_UnlockRead;
    pub const JPC_BodyLockInterface_LockWrite = __root.JPC_BodyLockInterface_LockWrite;
    pub const JPC_BodyLockInterface_UnlockWrite = __root.JPC_BodyLockInterface_UnlockWrite;
    pub const LockRead = __root.JPC_BodyLockInterface_LockRead;
    pub const UnlockRead = __root.JPC_BodyLockInterface_UnlockRead;
    pub const LockWrite = __root.JPC_BodyLockInterface_LockWrite;
    pub const UnlockWrite = __root.JPC_BodyLockInterface_UnlockWrite;
};
pub const JPC_BodyLockInterface = struct_JPC_BodyLockInterface;
pub const struct_JPC_NarrowPhaseQuery = opaque {
    pub const JPC_NarrowPhaseQuery_CastRay = __root.JPC_NarrowPhaseQuery_CastRay;
    pub const CastRay = __root.JPC_NarrowPhaseQuery_CastRay;
};
pub const JPC_NarrowPhaseQuery = struct_JPC_NarrowPhaseQuery;
pub const struct_JPC_ShapeSettings = opaque {
    pub const JPC_ShapeSettings_AddRef = __root.JPC_ShapeSettings_AddRef;
    pub const JPC_ShapeSettings_Release = __root.JPC_ShapeSettings_Release;
    pub const JPC_ShapeSettings_GetRefCount = __root.JPC_ShapeSettings_GetRefCount;
    pub const JPC_ShapeSettings_CreateShape = __root.JPC_ShapeSettings_CreateShape;
    pub const JPC_ShapeSettings_GetUserData = __root.JPC_ShapeSettings_GetUserData;
    pub const JPC_ShapeSettings_SetUserData = __root.JPC_ShapeSettings_SetUserData;
    pub const JPC_RotatedTranslatedShapeSettings_Create = __root.JPC_RotatedTranslatedShapeSettings_Create;
    pub const JPC_ScaledShapeSettings_Create = __root.JPC_ScaledShapeSettings_Create;
    pub const JPC_OffsetCenterOfMassShapeSettings_Create = __root.JPC_OffsetCenterOfMassShapeSettings_Create;
    pub const AddRef = __root.JPC_ShapeSettings_AddRef;
    pub const Release = __root.JPC_ShapeSettings_Release;
    pub const GetRefCount = __root.JPC_ShapeSettings_GetRefCount;
    pub const CreateShape = __root.JPC_ShapeSettings_CreateShape;
    pub const GetUserData = __root.JPC_ShapeSettings_GetUserData;
    pub const SetUserData = __root.JPC_ShapeSettings_SetUserData;
    pub const Create = __root.JPC_RotatedTranslatedShapeSettings_Create;
};
pub const JPC_ShapeSettings = struct_JPC_ShapeSettings;
pub const struct_JPC_ConvexShapeSettings = opaque {
    pub const JPC_ConvexShapeSettings_GetMaterial = __root.JPC_ConvexShapeSettings_GetMaterial;
    pub const JPC_ConvexShapeSettings_SetMaterial = __root.JPC_ConvexShapeSettings_SetMaterial;
    pub const JPC_ConvexShapeSettings_GetDensity = __root.JPC_ConvexShapeSettings_GetDensity;
    pub const JPC_ConvexShapeSettings_SetDensity = __root.JPC_ConvexShapeSettings_SetDensity;
    pub const GetMaterial = __root.JPC_ConvexShapeSettings_GetMaterial;
    pub const SetMaterial = __root.JPC_ConvexShapeSettings_SetMaterial;
    pub const GetDensity = __root.JPC_ConvexShapeSettings_GetDensity;
    pub const SetDensity = __root.JPC_ConvexShapeSettings_SetDensity;
};
pub const JPC_ConvexShapeSettings = struct_JPC_ConvexShapeSettings;
pub const struct_JPC_BoxShapeSettings = opaque {
    pub const JPC_BoxShapeSettings_GetHalfExtent = __root.JPC_BoxShapeSettings_GetHalfExtent;
    pub const JPC_BoxShapeSettings_SetHalfExtent = __root.JPC_BoxShapeSettings_SetHalfExtent;
    pub const JPC_BoxShapeSettings_GetConvexRadius = __root.JPC_BoxShapeSettings_GetConvexRadius;
    pub const JPC_BoxShapeSettings_SetConvexRadius = __root.JPC_BoxShapeSettings_SetConvexRadius;
    pub const GetHalfExtent = __root.JPC_BoxShapeSettings_GetHalfExtent;
    pub const SetHalfExtent = __root.JPC_BoxShapeSettings_SetHalfExtent;
    pub const GetConvexRadius = __root.JPC_BoxShapeSettings_GetConvexRadius;
    pub const SetConvexRadius = __root.JPC_BoxShapeSettings_SetConvexRadius;
};
pub const JPC_BoxShapeSettings = struct_JPC_BoxShapeSettings;
pub const struct_JPC_SphereShapeSettings = opaque {
    pub const JPC_SphereShapeSettings_GetRadius = __root.JPC_SphereShapeSettings_GetRadius;
    pub const JPC_SphereShapeSettings_SetRadius = __root.JPC_SphereShapeSettings_SetRadius;
    pub const GetRadius = __root.JPC_SphereShapeSettings_GetRadius;
    pub const SetRadius = __root.JPC_SphereShapeSettings_SetRadius;
};
pub const JPC_SphereShapeSettings = struct_JPC_SphereShapeSettings;
pub const struct_JPC_TriangleShapeSettings = opaque {
    pub const JPC_TriangleShapeSettings_SetVertices = __root.JPC_TriangleShapeSettings_SetVertices;
    pub const JPC_TriangleShapeSettings_GetVertices = __root.JPC_TriangleShapeSettings_GetVertices;
    pub const JPC_TriangleShapeSettings_GetConvexRadius = __root.JPC_TriangleShapeSettings_GetConvexRadius;
    pub const JPC_TriangleShapeSettings_SetConvexRadius = __root.JPC_TriangleShapeSettings_SetConvexRadius;
    pub const SetVertices = __root.JPC_TriangleShapeSettings_SetVertices;
    pub const GetVertices = __root.JPC_TriangleShapeSettings_GetVertices;
    pub const GetConvexRadius = __root.JPC_TriangleShapeSettings_GetConvexRadius;
    pub const SetConvexRadius = __root.JPC_TriangleShapeSettings_SetConvexRadius;
};
pub const JPC_TriangleShapeSettings = struct_JPC_TriangleShapeSettings;
pub const struct_JPC_CapsuleShapeSettings = opaque {
    pub const JPC_CapsuleShapeSettings_GetHalfHeight = __root.JPC_CapsuleShapeSettings_GetHalfHeight;
    pub const JPC_CapsuleShapeSettings_SetHalfHeight = __root.JPC_CapsuleShapeSettings_SetHalfHeight;
    pub const JPC_CapsuleShapeSettings_GetRadius = __root.JPC_CapsuleShapeSettings_GetRadius;
    pub const JPC_CapsuleShapeSettings_SetRadius = __root.JPC_CapsuleShapeSettings_SetRadius;
    pub const GetHalfHeight = __root.JPC_CapsuleShapeSettings_GetHalfHeight;
    pub const SetHalfHeight = __root.JPC_CapsuleShapeSettings_SetHalfHeight;
    pub const GetRadius = __root.JPC_CapsuleShapeSettings_GetRadius;
    pub const SetRadius = __root.JPC_CapsuleShapeSettings_SetRadius;
};
pub const JPC_CapsuleShapeSettings = struct_JPC_CapsuleShapeSettings;
pub const struct_JPC_TaperedCapsuleShapeSettings = opaque {
    pub const JPC_TaperedCapsuleShapeSettings_GetHalfHeight = __root.JPC_TaperedCapsuleShapeSettings_GetHalfHeight;
    pub const JPC_TaperedCapsuleShapeSettings_SetHalfHeight = __root.JPC_TaperedCapsuleShapeSettings_SetHalfHeight;
    pub const JPC_TaperedCapsuleShapeSettings_GetTopRadius = __root.JPC_TaperedCapsuleShapeSettings_GetTopRadius;
    pub const JPC_TaperedCapsuleShapeSettings_SetTopRadius = __root.JPC_TaperedCapsuleShapeSettings_SetTopRadius;
    pub const JPC_TaperedCapsuleShapeSettings_GetBottomRadius = __root.JPC_TaperedCapsuleShapeSettings_GetBottomRadius;
    pub const JPC_TaperedCapsuleShapeSettings_SetBottomRadius = __root.JPC_TaperedCapsuleShapeSettings_SetBottomRadius;
    pub const GetHalfHeight = __root.JPC_TaperedCapsuleShapeSettings_GetHalfHeight;
    pub const SetHalfHeight = __root.JPC_TaperedCapsuleShapeSettings_SetHalfHeight;
    pub const GetTopRadius = __root.JPC_TaperedCapsuleShapeSettings_GetTopRadius;
    pub const SetTopRadius = __root.JPC_TaperedCapsuleShapeSettings_SetTopRadius;
    pub const GetBottomRadius = __root.JPC_TaperedCapsuleShapeSettings_GetBottomRadius;
    pub const SetBottomRadius = __root.JPC_TaperedCapsuleShapeSettings_SetBottomRadius;
};
pub const JPC_TaperedCapsuleShapeSettings = struct_JPC_TaperedCapsuleShapeSettings;
pub const struct_JPC_CylinderShapeSettings = opaque {
    pub const JPC_CylinderShapeSettings_GetConvexRadius = __root.JPC_CylinderShapeSettings_GetConvexRadius;
    pub const JPC_CylinderShapeSettings_SetConvexRadius = __root.JPC_CylinderShapeSettings_SetConvexRadius;
    pub const JPC_CylinderShapeSettings_GetHalfHeight = __root.JPC_CylinderShapeSettings_GetHalfHeight;
    pub const JPC_CylinderShapeSettings_SetHalfHeight = __root.JPC_CylinderShapeSettings_SetHalfHeight;
    pub const JPC_CylinderShapeSettings_GetRadius = __root.JPC_CylinderShapeSettings_GetRadius;
    pub const JPC_CylinderShapeSettings_SetRadius = __root.JPC_CylinderShapeSettings_SetRadius;
    pub const GetConvexRadius = __root.JPC_CylinderShapeSettings_GetConvexRadius;
    pub const SetConvexRadius = __root.JPC_CylinderShapeSettings_SetConvexRadius;
    pub const GetHalfHeight = __root.JPC_CylinderShapeSettings_GetHalfHeight;
    pub const SetHalfHeight = __root.JPC_CylinderShapeSettings_SetHalfHeight;
    pub const GetRadius = __root.JPC_CylinderShapeSettings_GetRadius;
    pub const SetRadius = __root.JPC_CylinderShapeSettings_SetRadius;
};
pub const JPC_CylinderShapeSettings = struct_JPC_CylinderShapeSettings;
pub const struct_JPC_ConvexHullShapeSettings = opaque {
    pub const JPC_ConvexHullShapeSettings_GetMaxConvexRadius = __root.JPC_ConvexHullShapeSettings_GetMaxConvexRadius;
    pub const JPC_ConvexHullShapeSettings_SetMaxConvexRadius = __root.JPC_ConvexHullShapeSettings_SetMaxConvexRadius;
    pub const JPC_ConvexHullShapeSettings_GetMaxErrorConvexRadius = __root.JPC_ConvexHullShapeSettings_GetMaxErrorConvexRadius;
    pub const JPC_ConvexHullShapeSettings_SetMaxErrorConvexRadius = __root.JPC_ConvexHullShapeSettings_SetMaxErrorConvexRadius;
    pub const JPC_ConvexHullShapeSettings_GetHullTolerance = __root.JPC_ConvexHullShapeSettings_GetHullTolerance;
    pub const JPC_ConvexHullShapeSettings_SetHullTolerance = __root.JPC_ConvexHullShapeSettings_SetHullTolerance;
    pub const GetMaxConvexRadius = __root.JPC_ConvexHullShapeSettings_GetMaxConvexRadius;
    pub const SetMaxConvexRadius = __root.JPC_ConvexHullShapeSettings_SetMaxConvexRadius;
    pub const GetMaxErrorConvexRadius = __root.JPC_ConvexHullShapeSettings_GetMaxErrorConvexRadius;
    pub const SetMaxErrorConvexRadius = __root.JPC_ConvexHullShapeSettings_SetMaxErrorConvexRadius;
    pub const GetHullTolerance = __root.JPC_ConvexHullShapeSettings_GetHullTolerance;
    pub const SetHullTolerance = __root.JPC_ConvexHullShapeSettings_SetHullTolerance;
};
pub const JPC_ConvexHullShapeSettings = struct_JPC_ConvexHullShapeSettings;
pub const struct_JPC_HeightFieldShapeSettings = opaque {
    pub const JPC_HeightFieldShapeSettings_GetOffset = __root.JPC_HeightFieldShapeSettings_GetOffset;
    pub const JPC_HeightFieldShapeSettings_SetOffset = __root.JPC_HeightFieldShapeSettings_SetOffset;
    pub const JPC_HeightFieldShapeSettings_GetScale = __root.JPC_HeightFieldShapeSettings_GetScale;
    pub const JPC_HeightFieldShapeSettings_SetScale = __root.JPC_HeightFieldShapeSettings_SetScale;
    pub const JPC_HeightFieldShapeSettings_GetBlockSize = __root.JPC_HeightFieldShapeSettings_GetBlockSize;
    pub const JPC_HeightFieldShapeSettings_SetBlockSize = __root.JPC_HeightFieldShapeSettings_SetBlockSize;
    pub const JPC_HeightFieldShapeSettings_GetBitsPerSample = __root.JPC_HeightFieldShapeSettings_GetBitsPerSample;
    pub const JPC_HeightFieldShapeSettings_SetBitsPerSample = __root.JPC_HeightFieldShapeSettings_SetBitsPerSample;
    pub const GetOffset = __root.JPC_HeightFieldShapeSettings_GetOffset;
    pub const SetOffset = __root.JPC_HeightFieldShapeSettings_SetOffset;
    pub const GetScale = __root.JPC_HeightFieldShapeSettings_GetScale;
    pub const SetScale = __root.JPC_HeightFieldShapeSettings_SetScale;
    pub const GetBlockSize = __root.JPC_HeightFieldShapeSettings_GetBlockSize;
    pub const SetBlockSize = __root.JPC_HeightFieldShapeSettings_SetBlockSize;
    pub const GetBitsPerSample = __root.JPC_HeightFieldShapeSettings_GetBitsPerSample;
    pub const SetBitsPerSample = __root.JPC_HeightFieldShapeSettings_SetBitsPerSample;
};
pub const JPC_HeightFieldShapeSettings = struct_JPC_HeightFieldShapeSettings;
pub const struct_JPC_MeshShapeSettings = opaque {
    pub const JPC_MeshShapeSettings_GetMaxTrianglesPerLeaf = __root.JPC_MeshShapeSettings_GetMaxTrianglesPerLeaf;
    pub const JPC_MeshShapeSettings_SetMaxTrianglesPerLeaf = __root.JPC_MeshShapeSettings_SetMaxTrianglesPerLeaf;
    pub const JPC_MeshShapeSettings_Sanitize = __root.JPC_MeshShapeSettings_Sanitize;
    pub const GetMaxTrianglesPerLeaf = __root.JPC_MeshShapeSettings_GetMaxTrianglesPerLeaf;
    pub const SetMaxTrianglesPerLeaf = __root.JPC_MeshShapeSettings_SetMaxTrianglesPerLeaf;
    pub const Sanitize = __root.JPC_MeshShapeSettings_Sanitize;
};
pub const JPC_MeshShapeSettings = struct_JPC_MeshShapeSettings;
pub const struct_JPC_DecoratedShapeSettings = opaque {};
pub const JPC_DecoratedShapeSettings = struct_JPC_DecoratedShapeSettings;
pub const struct_JPC_CompoundShapeSettings = opaque {
    pub const JPC_CompoundShapeSettings_AddShape = __root.JPC_CompoundShapeSettings_AddShape;
    pub const AddShape = __root.JPC_CompoundShapeSettings_AddShape;
};
pub const JPC_CompoundShapeSettings = struct_JPC_CompoundShapeSettings;
pub const struct_JPC_CharacterContactSettings = opaque {};
pub const JPC_CharacterContactSettings = struct_JPC_CharacterContactSettings;
pub const struct_JPC_ConstraintSettings = opaque {
    pub const JPC_ConstraintSettings_AddRef = __root.JPC_ConstraintSettings_AddRef;
    pub const JPC_ConstraintSettings_Release = __root.JPC_ConstraintSettings_Release;
    pub const JPC_ConstraintSettings_GetRefCount = __root.JPC_ConstraintSettings_GetRefCount;
    pub const JPC_ConstraintSettings_GetUserData = __root.JPC_ConstraintSettings_GetUserData;
    pub const JPC_ConstraintSettings_SetUserData = __root.JPC_ConstraintSettings_SetUserData;
    pub const AddRef = __root.JPC_ConstraintSettings_AddRef;
    pub const Release = __root.JPC_ConstraintSettings_Release;
    pub const GetRefCount = __root.JPC_ConstraintSettings_GetRefCount;
    pub const GetUserData = __root.JPC_ConstraintSettings_GetUserData;
    pub const SetUserData = __root.JPC_ConstraintSettings_SetUserData;
};
pub const JPC_ConstraintSettings = struct_JPC_ConstraintSettings;
pub const struct_JPC_TwoBodyConstraintSettings = opaque {
    pub const JPC_TwoBodyConstraintSettings_CreateConstraint = __root.JPC_TwoBodyConstraintSettings_CreateConstraint;
    pub const CreateConstraint = __root.JPC_TwoBodyConstraintSettings_CreateConstraint;
};
pub const JPC_TwoBodyConstraintSettings = struct_JPC_TwoBodyConstraintSettings;
pub const struct_JPC_FixedConstraintSettings = opaque {
    pub const JPC_FixedConstraintSettings_SetSpace = __root.JPC_FixedConstraintSettings_SetSpace;
    pub const JPC_FixedConstraintSettings_SetAutoDetectPoint = __root.JPC_FixedConstraintSettings_SetAutoDetectPoint;
    pub const SetSpace = __root.JPC_FixedConstraintSettings_SetSpace;
    pub const SetAutoDetectPoint = __root.JPC_FixedConstraintSettings_SetAutoDetectPoint;
};
pub const JPC_FixedConstraintSettings = struct_JPC_FixedConstraintSettings;
pub const struct_JPC_PhysicsSystem = opaque {
    pub const JPC_PhysicsSystem_Destroy = __root.JPC_PhysicsSystem_Destroy;
    pub const JPC_PhysicsSystem_SetBodyActivationListener = __root.JPC_PhysicsSystem_SetBodyActivationListener;
    pub const JPC_PhysicsSystem_GetBodyActivationListener = __root.JPC_PhysicsSystem_GetBodyActivationListener;
    pub const JPC_PhysicsSystem_SetContactListener = __root.JPC_PhysicsSystem_SetContactListener;
    pub const JPC_PhysicsSystem_GetContactListener = __root.JPC_PhysicsSystem_GetContactListener;
    pub const JPC_PhysicsSystem_GetNumBodies = __root.JPC_PhysicsSystem_GetNumBodies;
    pub const JPC_PhysicsSystem_GetNumActiveBodies = __root.JPC_PhysicsSystem_GetNumActiveBodies;
    pub const JPC_PhysicsSystem_GetMaxBodies = __root.JPC_PhysicsSystem_GetMaxBodies;
    pub const JPC_PhysicsSystem_GetGravity = __root.JPC_PhysicsSystem_GetGravity;
    pub const JPC_PhysicsSystem_SetGravity = __root.JPC_PhysicsSystem_SetGravity;
    pub const JPC_PhysicsSystem_GetBodyInterface = __root.JPC_PhysicsSystem_GetBodyInterface;
    pub const JPC_PhysicsSystem_GetBodyInterfaceNoLock = __root.JPC_PhysicsSystem_GetBodyInterfaceNoLock;
    pub const JPC_PhysicsSystem_OptimizeBroadPhase = __root.JPC_PhysicsSystem_OptimizeBroadPhase;
    pub const JPC_PhysicsSystem_AddStepListener = __root.JPC_PhysicsSystem_AddStepListener;
    pub const JPC_PhysicsSystem_RemoveStepListener = __root.JPC_PhysicsSystem_RemoveStepListener;
    pub const JPC_PhysicsSystem_AddConstraint = __root.JPC_PhysicsSystem_AddConstraint;
    pub const JPC_PhysicsSystem_RemoveConstraint = __root.JPC_PhysicsSystem_RemoveConstraint;
    pub const JPC_PhysicsSystem_Update = __root.JPC_PhysicsSystem_Update;
    pub const JPC_PhysicsSystem_GetBodyLockInterface = __root.JPC_PhysicsSystem_GetBodyLockInterface;
    pub const JPC_PhysicsSystem_GetBodyLockInterfaceNoLock = __root.JPC_PhysicsSystem_GetBodyLockInterfaceNoLock;
    pub const JPC_PhysicsSystem_GetNarrowPhaseQuery = __root.JPC_PhysicsSystem_GetNarrowPhaseQuery;
    pub const JPC_PhysicsSystem_GetNarrowPhaseQueryNoLock = __root.JPC_PhysicsSystem_GetNarrowPhaseQueryNoLock;
    pub const JPC_PhysicsSystem_GetBodyIDs = __root.JPC_PhysicsSystem_GetBodyIDs;
    pub const JPC_PhysicsSystem_GetActiveBodyIDs = __root.JPC_PhysicsSystem_GetActiveBodyIDs;
    pub const JPC_PhysicsSystem_GetBodiesUnsafe = __root.JPC_PhysicsSystem_GetBodiesUnsafe;
    pub const Destroy = __root.JPC_PhysicsSystem_Destroy;
    pub const SetBodyActivationListener = __root.JPC_PhysicsSystem_SetBodyActivationListener;
    pub const GetBodyActivationListener = __root.JPC_PhysicsSystem_GetBodyActivationListener;
    pub const SetContactListener = __root.JPC_PhysicsSystem_SetContactListener;
    pub const GetContactListener = __root.JPC_PhysicsSystem_GetContactListener;
    pub const GetNumBodies = __root.JPC_PhysicsSystem_GetNumBodies;
    pub const GetNumActiveBodies = __root.JPC_PhysicsSystem_GetNumActiveBodies;
    pub const GetMaxBodies = __root.JPC_PhysicsSystem_GetMaxBodies;
    pub const GetGravity = __root.JPC_PhysicsSystem_GetGravity;
    pub const SetGravity = __root.JPC_PhysicsSystem_SetGravity;
    pub const GetBodyInterface = __root.JPC_PhysicsSystem_GetBodyInterface;
    pub const GetBodyInterfaceNoLock = __root.JPC_PhysicsSystem_GetBodyInterfaceNoLock;
    pub const OptimizeBroadPhase = __root.JPC_PhysicsSystem_OptimizeBroadPhase;
    pub const AddStepListener = __root.JPC_PhysicsSystem_AddStepListener;
    pub const RemoveStepListener = __root.JPC_PhysicsSystem_RemoveStepListener;
    pub const AddConstraint = __root.JPC_PhysicsSystem_AddConstraint;
    pub const RemoveConstraint = __root.JPC_PhysicsSystem_RemoveConstraint;
    pub const Update = __root.JPC_PhysicsSystem_Update;
    pub const GetBodyLockInterface = __root.JPC_PhysicsSystem_GetBodyLockInterface;
    pub const GetBodyLockInterfaceNoLock = __root.JPC_PhysicsSystem_GetBodyLockInterfaceNoLock;
    pub const GetNarrowPhaseQuery = __root.JPC_PhysicsSystem_GetNarrowPhaseQuery;
    pub const GetNarrowPhaseQueryNoLock = __root.JPC_PhysicsSystem_GetNarrowPhaseQueryNoLock;
    pub const GetBodyIDs = __root.JPC_PhysicsSystem_GetBodyIDs;
    pub const GetActiveBodyIDs = __root.JPC_PhysicsSystem_GetActiveBodyIDs;
    pub const GetBodiesUnsafe = __root.JPC_PhysicsSystem_GetBodiesUnsafe;
};
pub const JPC_PhysicsSystem = struct_JPC_PhysicsSystem;
pub const struct_JPC_SharedMutex = opaque {};
pub const JPC_SharedMutex = struct_JPC_SharedMutex;
pub const struct_JPC_Shape = opaque {
    pub const JPC_Shape_AddRef = __root.JPC_Shape_AddRef;
    pub const JPC_Shape_Release = __root.JPC_Shape_Release;
    pub const JPC_Shape_GetRefCount = __root.JPC_Shape_GetRefCount;
    pub const JPC_Shape_GetType = __root.JPC_Shape_GetType;
    pub const JPC_Shape_GetSubType = __root.JPC_Shape_GetSubType;
    pub const JPC_Shape_GetUserData = __root.JPC_Shape_GetUserData;
    pub const JPC_Shape_SetUserData = __root.JPC_Shape_SetUserData;
    pub const JPC_Shape_GetVolume = __root.JPC_Shape_GetVolume;
    pub const JPC_Shape_GetCenterOfMass = __root.JPC_Shape_GetCenterOfMass;
    pub const JPC_Shape_GetLocalBounds = __root.JPC_Shape_GetLocalBounds;
    pub const JPC_Shape_GetSurfaceNormal = __root.JPC_Shape_GetSurfaceNormal;
    pub const JPC_Shape_GetSupportingFace = __root.JPC_Shape_GetSupportingFace;
    pub const JPC_Shape_CastRay = __root.JPC_Shape_CastRay;
    pub const JPC_Shape_SaveBinaryState = __root.JPC_Shape_SaveBinaryState;
    pub const JPC_Shape_SaveWithChildren = __root.JPC_Shape_SaveWithChildren;
    pub const JPC_Shape_SaveWithChildren_All = __root.JPC_Shape_SaveWithChildren_All;
    pub const AddRef = __root.JPC_Shape_AddRef;
    pub const Release = __root.JPC_Shape_Release;
    pub const GetRefCount = __root.JPC_Shape_GetRefCount;
    pub const GetType = __root.JPC_Shape_GetType;
    pub const GetSubType = __root.JPC_Shape_GetSubType;
    pub const GetUserData = __root.JPC_Shape_GetUserData;
    pub const SetUserData = __root.JPC_Shape_SetUserData;
    pub const GetVolume = __root.JPC_Shape_GetVolume;
    pub const GetCenterOfMass = __root.JPC_Shape_GetCenterOfMass;
    pub const GetLocalBounds = __root.JPC_Shape_GetLocalBounds;
    pub const GetSurfaceNormal = __root.JPC_Shape_GetSurfaceNormal;
    pub const GetSupportingFace = __root.JPC_Shape_GetSupportingFace;
    pub const CastRay = __root.JPC_Shape_CastRay;
    pub const SaveBinaryState = __root.JPC_Shape_SaveBinaryState;
    pub const SaveWithChildren = __root.JPC_Shape_SaveWithChildren;
    pub const All = __root.JPC_Shape_SaveWithChildren_All;
};
pub const JPC_Shape = struct_JPC_Shape;
pub const struct_JPC_BoxShape = opaque {
    pub const JPC_BoxShape_GetHalfExtent = __root.JPC_BoxShape_GetHalfExtent;
    pub const GetHalfExtent = __root.JPC_BoxShape_GetHalfExtent;
};
pub const JPC_BoxShape = struct_JPC_BoxShape;
pub const struct_JPC_ConvexHullShape = opaque {
    pub const JPC_ConvexHullShape_GetNumPoints = __root.JPC_ConvexHullShape_GetNumPoints;
    pub const JPC_ConvexHullShape_GetPoint = __root.JPC_ConvexHullShape_GetPoint;
    pub const JPC_ConvexHullShape_GetNumFaces = __root.JPC_ConvexHullShape_GetNumFaces;
    pub const JPC_ConvexHullShape_GetNumVerticesInFace = __root.JPC_ConvexHullShape_GetNumVerticesInFace;
    pub const JPC_ConvexHullShape_GetFaceVertices = __root.JPC_ConvexHullShape_GetFaceVertices;
    pub const GetNumPoints = __root.JPC_ConvexHullShape_GetNumPoints;
    pub const GetPoint = __root.JPC_ConvexHullShape_GetPoint;
    pub const GetNumFaces = __root.JPC_ConvexHullShape_GetNumFaces;
    pub const GetNumVerticesInFace = __root.JPC_ConvexHullShape_GetNumVerticesInFace;
    pub const GetFaceVertices = __root.JPC_ConvexHullShape_GetFaceVertices;
};
pub const JPC_ConvexHullShape = struct_JPC_ConvexHullShape;
pub const struct_JPC_DecoratedShape = opaque {
    pub const JPC_DecoratedShape_GetInnerShape = __root.JPC_DecoratedShape_GetInnerShape;
    pub const GetInnerShape = __root.JPC_DecoratedShape_GetInnerShape;
};
pub const JPC_DecoratedShape = struct_JPC_DecoratedShape;
pub const struct_JPC_RotatedTranslatedShape = opaque {
    pub const JPC_RotatedTranslatedShape_GetRotation = __root.JPC_RotatedTranslatedShape_GetRotation;
    pub const JPC_RotatedTranslatedShape_GetPosition = __root.JPC_RotatedTranslatedShape_GetPosition;
    pub const GetRotation = __root.JPC_RotatedTranslatedShape_GetRotation;
    pub const GetPosition = __root.JPC_RotatedTranslatedShape_GetPosition;
};
pub const JPC_RotatedTranslatedShape = struct_JPC_RotatedTranslatedShape;
pub const struct_JPC_ShapeToIDMap = opaque {
    pub const JPC_ShapeToIDMap_Add = __root.JPC_ShapeToIDMap_Add;
    pub const JPC_ShapeToIDMap_Destroy = __root.JPC_ShapeToIDMap_Destroy;
    pub const JPC_IDToShapeMap_Destroy = __root.JPC_IDToShapeMap_Destroy;
    pub const Add = __root.JPC_ShapeToIDMap_Add;
    pub const Destroy = __root.JPC_ShapeToIDMap_Destroy;
};
pub const JPC_ShapeToIDMap = struct_JPC_ShapeToIDMap;
pub const struct_JPC_MaterialToIDMap = opaque {
    pub const JPC_MaterialToIDMap_Add = __root.JPC_MaterialToIDMap_Add;
    pub const JPC_MaterialToIDMap_Destroy = __root.JPC_MaterialToIDMap_Destroy;
    pub const Add = __root.JPC_MaterialToIDMap_Add;
    pub const Destroy = __root.JPC_MaterialToIDMap_Destroy;
};
pub const JPC_MaterialToIDMap = struct_JPC_MaterialToIDMap;
pub const struct_JPC_IDToShapeMap = opaque {
    pub const JPC_IDToShapeMap_Add = __root.JPC_IDToShapeMap_Add;
    pub const Add = __root.JPC_IDToShapeMap_Add;
};
pub const JPC_IDToShapeMap = struct_JPC_IDToShapeMap;
pub const struct_JPC_IDToMaterialMap = opaque {
    pub const JPC_IDToMaterialMap_Add = __root.JPC_IDToMaterialMap_Add;
    pub const JPC_IDToMaterialMap_Destroy = __root.JPC_IDToMaterialMap_Destroy;
    pub const Add = __root.JPC_IDToMaterialMap_Add;
    pub const Destroy = __root.JPC_IDToMaterialMap_Destroy;
};
pub const JPC_IDToMaterialMap = struct_JPC_IDToMaterialMap;
pub const struct_JPC_Constraint = opaque {
    pub const JPC_Constraint_AddRef = __root.JPC_Constraint_AddRef;
    pub const JPC_Constraint_Release = __root.JPC_Constraint_Release;
    pub const JPC_Constraint_GetRefCount = __root.JPC_Constraint_GetRefCount;
    pub const JPC_Constraint_GetType = __root.JPC_Constraint_GetType;
    pub const JPC_Constraint_GetSubType = __root.JPC_Constraint_GetSubType;
    pub const JPC_Constraint_GetUserData = __root.JPC_Constraint_GetUserData;
    pub const JPC_Constraint_SetUserData = __root.JPC_Constraint_SetUserData;
    pub const AddRef = __root.JPC_Constraint_AddRef;
    pub const Release = __root.JPC_Constraint_Release;
    pub const GetRefCount = __root.JPC_Constraint_GetRefCount;
    pub const GetType = __root.JPC_Constraint_GetType;
    pub const GetSubType = __root.JPC_Constraint_GetSubType;
    pub const GetUserData = __root.JPC_Constraint_GetUserData;
    pub const SetUserData = __root.JPC_Constraint_SetUserData;
};
pub const JPC_Constraint = struct_JPC_Constraint;
pub const struct_JPC_PhysicsMaterial = opaque {};
pub const JPC_PhysicsMaterial = struct_JPC_PhysicsMaterial;
pub const struct_JPC_GroupFilter = opaque {};
pub const JPC_GroupFilter = struct_JPC_GroupFilter;
pub const struct_JPC_Character = opaque {
    pub const JPC_Character_Destroy = __root.JPC_Character_Destroy;
    pub const JPC_Character_AddToPhysicsSystem = __root.JPC_Character_AddToPhysicsSystem;
    pub const JPC_Character_RemoveFromPhysicsSystem = __root.JPC_Character_RemoveFromPhysicsSystem;
    pub const JPC_Character_GetPosition = __root.JPC_Character_GetPosition;
    pub const JPC_Character_SetPosition = __root.JPC_Character_SetPosition;
    pub const JPC_Character_GetLinearVelocity = __root.JPC_Character_GetLinearVelocity;
    pub const JPC_Character_SetLinearVelocity = __root.JPC_Character_SetLinearVelocity;
    pub const Destroy = __root.JPC_Character_Destroy;
    pub const AddToPhysicsSystem = __root.JPC_Character_AddToPhysicsSystem;
    pub const RemoveFromPhysicsSystem = __root.JPC_Character_RemoveFromPhysicsSystem;
    pub const GetPosition = __root.JPC_Character_GetPosition;
    pub const SetPosition = __root.JPC_Character_SetPosition;
    pub const GetLinearVelocity = __root.JPC_Character_GetLinearVelocity;
    pub const SetLinearVelocity = __root.JPC_Character_SetLinearVelocity;
};
pub const JPC_Character = struct_JPC_Character;
pub const struct_JPC_CharacterVirtual = opaque {
    pub const JPC_CharacterVirtual_Destroy = __root.JPC_CharacterVirtual_Destroy;
    pub const JPC_CharacterVirtual_Update = __root.JPC_CharacterVirtual_Update;
    pub const JPC_CharacterVirtual_ExtendedUpdate = __root.JPC_CharacterVirtual_ExtendedUpdate;
    pub const JPC_CharacterVirtual_SetListener = __root.JPC_CharacterVirtual_SetListener;
    pub const JPC_CharacterVirtual_UpdateGroundVelocity = __root.JPC_CharacterVirtual_UpdateGroundVelocity;
    pub const JPC_CharacterVirtual_GetGroundVelocity = __root.JPC_CharacterVirtual_GetGroundVelocity;
    pub const JPC_CharacterVirtual_GetGroundState = __root.JPC_CharacterVirtual_GetGroundState;
    pub const JPC_CharacterVirtual_GetPosition = __root.JPC_CharacterVirtual_GetPosition;
    pub const JPC_CharacterVirtual_SetPosition = __root.JPC_CharacterVirtual_SetPosition;
    pub const JPC_CharacterVirtual_GetRotation = __root.JPC_CharacterVirtual_GetRotation;
    pub const JPC_CharacterVirtual_SetRotation = __root.JPC_CharacterVirtual_SetRotation;
    pub const JPC_CharacterVirtual_GetLinearVelocity = __root.JPC_CharacterVirtual_GetLinearVelocity;
    pub const JPC_CharacterVirtual_SetLinearVelocity = __root.JPC_CharacterVirtual_SetLinearVelocity;
    pub const Destroy = __root.JPC_CharacterVirtual_Destroy;
    pub const Update = __root.JPC_CharacterVirtual_Update;
    pub const ExtendedUpdate = __root.JPC_CharacterVirtual_ExtendedUpdate;
    pub const SetListener = __root.JPC_CharacterVirtual_SetListener;
    pub const UpdateGroundVelocity = __root.JPC_CharacterVirtual_UpdateGroundVelocity;
    pub const GetGroundVelocity = __root.JPC_CharacterVirtual_GetGroundVelocity;
    pub const GetGroundState = __root.JPC_CharacterVirtual_GetGroundState;
    pub const GetPosition = __root.JPC_CharacterVirtual_GetPosition;
    pub const SetPosition = __root.JPC_CharacterVirtual_SetPosition;
    pub const GetRotation = __root.JPC_CharacterVirtual_GetRotation;
    pub const SetRotation = __root.JPC_CharacterVirtual_SetRotation;
    pub const GetLinearVelocity = __root.JPC_CharacterVirtual_GetLinearVelocity;
    pub const SetLinearVelocity = __root.JPC_CharacterVirtual_SetLinearVelocity;
};
pub const JPC_CharacterVirtual = struct_JPC_CharacterVirtual;
pub const struct_JPC_MassProperties = extern struct {
    mass: f32 align(16) = 0,
    inertia: [16]f32 align(16) = @import("std").mem.zeroes([16]f32),
};
pub const JPC_MassProperties = struct_JPC_MassProperties;
pub const struct_JPC_MotionProperties = extern struct {
    linear_velocity: [4]f32 align(16) = @import("std").mem.zeroes([4]f32),
    angular_velocity: [4]f32 = @import("std").mem.zeroes([4]f32),
    inv_inertia_diagonal: [4]f32 = @import("std").mem.zeroes([4]f32),
    inertia_rotation: [4]f32 = @import("std").mem.zeroes([4]f32),
    force: [3]f32 = @import("std").mem.zeroes([3]f32),
    torque: [3]f32 = @import("std").mem.zeroes([3]f32),
    inv_mass: f32 = 0,
    linear_damping: f32 = 0,
    angular_damping: f32 = 0,
    max_linear_velocity: f32 = 0,
    max_angular_velocity: f32 = 0,
    gravity_factor: f32 = 0,
    index_in_active_bodies: u32 = 0,
    island_index: u32 = 0,
    motion_quality: JPC_MotionQuality = 0,
    allow_sleeping: bool = false,
    allowed_DOFs: JPC_AllowedDOFs = 0,
    num_velocity_steps_override: u8 = 0,
    num_position_steps_override: u8 = 0,
    reserved: [53]u8 align(16) = @import("std").mem.zeroes([53]u8),
    cached_motion_type: JPC_MotionType = 0,
    pub const JPC_MotionProperties_GetMotionQuality = __root.JPC_MotionProperties_GetMotionQuality;
    pub const JPC_MotionProperties_GetLinearVelocity = __root.JPC_MotionProperties_GetLinearVelocity;
    pub const JPC_MotionProperties_SetLinearVelocity = __root.JPC_MotionProperties_SetLinearVelocity;
    pub const JPC_MotionProperties_SetLinearVelocityClamped = __root.JPC_MotionProperties_SetLinearVelocityClamped;
    pub const JPC_MotionProperties_GetAngularVelocity = __root.JPC_MotionProperties_GetAngularVelocity;
    pub const JPC_MotionProperties_SetAngularVelocity = __root.JPC_MotionProperties_SetAngularVelocity;
    pub const JPC_MotionProperties_SetAngularVelocityClamped = __root.JPC_MotionProperties_SetAngularVelocityClamped;
    pub const JPC_MotionProperties_MoveKinematic = __root.JPC_MotionProperties_MoveKinematic;
    pub const JPC_MotionProperties_ClampLinearVelocity = __root.JPC_MotionProperties_ClampLinearVelocity;
    pub const JPC_MotionProperties_ClampAngularVelocity = __root.JPC_MotionProperties_ClampAngularVelocity;
    pub const JPC_MotionProperties_GetLinearDamping = __root.JPC_MotionProperties_GetLinearDamping;
    pub const JPC_MotionProperties_SetLinearDamping = __root.JPC_MotionProperties_SetLinearDamping;
    pub const JPC_MotionProperties_GetAngularDamping = __root.JPC_MotionProperties_GetAngularDamping;
    pub const JPC_MotionProperties_SetAngularDamping = __root.JPC_MotionProperties_SetAngularDamping;
    pub const JPC_MotionProperties_GetGravityFactor = __root.JPC_MotionProperties_GetGravityFactor;
    pub const JPC_MotionProperties_SetGravityFactor = __root.JPC_MotionProperties_SetGravityFactor;
    pub const JPC_MotionProperties_SetMassProperties = __root.JPC_MotionProperties_SetMassProperties;
    pub const JPC_MotionProperties_GetInverseMass = __root.JPC_MotionProperties_GetInverseMass;
    pub const JPC_MotionProperties_SetInverseMass = __root.JPC_MotionProperties_SetInverseMass;
    pub const JPC_MotionProperties_GetInverseInertiaDiagonal = __root.JPC_MotionProperties_GetInverseInertiaDiagonal;
    pub const JPC_MotionProperties_GetInertiaRotation = __root.JPC_MotionProperties_GetInertiaRotation;
    pub const JPC_MotionProperties_SetInverseInertia = __root.JPC_MotionProperties_SetInverseInertia;
    pub const JPC_MotionProperties_GetLocalSpaceInverseInertia = __root.JPC_MotionProperties_GetLocalSpaceInverseInertia;
    pub const JPC_MotionProperties_GetInverseInertiaForRotation = __root.JPC_MotionProperties_GetInverseInertiaForRotation;
    pub const JPC_MotionProperties_MultiplyWorldSpaceInverseInertiaByVector = __root.JPC_MotionProperties_MultiplyWorldSpaceInverseInertiaByVector;
    pub const JPC_MotionProperties_GetPointVelocityCOM = __root.JPC_MotionProperties_GetPointVelocityCOM;
    pub const JPC_MotionProperties_GetMaxLinearVelocity = __root.JPC_MotionProperties_GetMaxLinearVelocity;
    pub const JPC_MotionProperties_SetMaxLinearVelocity = __root.JPC_MotionProperties_SetMaxLinearVelocity;
    pub const JPC_MotionProperties_GetMaxAngularVelocity = __root.JPC_MotionProperties_GetMaxAngularVelocity;
    pub const JPC_MotionProperties_SetMaxAngularVelocity = __root.JPC_MotionProperties_SetMaxAngularVelocity;
    pub const GetMotionQuality = __root.JPC_MotionProperties_GetMotionQuality;
    pub const GetLinearVelocity = __root.JPC_MotionProperties_GetLinearVelocity;
    pub const SetLinearVelocity = __root.JPC_MotionProperties_SetLinearVelocity;
    pub const SetLinearVelocityClamped = __root.JPC_MotionProperties_SetLinearVelocityClamped;
    pub const GetAngularVelocity = __root.JPC_MotionProperties_GetAngularVelocity;
    pub const SetAngularVelocity = __root.JPC_MotionProperties_SetAngularVelocity;
    pub const SetAngularVelocityClamped = __root.JPC_MotionProperties_SetAngularVelocityClamped;
    pub const MoveKinematic = __root.JPC_MotionProperties_MoveKinematic;
    pub const ClampLinearVelocity = __root.JPC_MotionProperties_ClampLinearVelocity;
    pub const ClampAngularVelocity = __root.JPC_MotionProperties_ClampAngularVelocity;
    pub const GetLinearDamping = __root.JPC_MotionProperties_GetLinearDamping;
    pub const SetLinearDamping = __root.JPC_MotionProperties_SetLinearDamping;
    pub const GetAngularDamping = __root.JPC_MotionProperties_GetAngularDamping;
    pub const SetAngularDamping = __root.JPC_MotionProperties_SetAngularDamping;
    pub const GetGravityFactor = __root.JPC_MotionProperties_GetGravityFactor;
    pub const SetGravityFactor = __root.JPC_MotionProperties_SetGravityFactor;
    pub const SetMassProperties = __root.JPC_MotionProperties_SetMassProperties;
    pub const GetInverseMass = __root.JPC_MotionProperties_GetInverseMass;
    pub const SetInverseMass = __root.JPC_MotionProperties_SetInverseMass;
    pub const GetInverseInertiaDiagonal = __root.JPC_MotionProperties_GetInverseInertiaDiagonal;
    pub const GetInertiaRotation = __root.JPC_MotionProperties_GetInertiaRotation;
    pub const SetInverseInertia = __root.JPC_MotionProperties_SetInverseInertia;
    pub const GetLocalSpaceInverseInertia = __root.JPC_MotionProperties_GetLocalSpaceInverseInertia;
    pub const GetInverseInertiaForRotation = __root.JPC_MotionProperties_GetInverseInertiaForRotation;
    pub const MultiplyWorldSpaceInverseInertiaByVector = __root.JPC_MotionProperties_MultiplyWorldSpaceInverseInertiaByVector;
    pub const GetPointVelocityCOM = __root.JPC_MotionProperties_GetPointVelocityCOM;
    pub const GetMaxLinearVelocity = __root.JPC_MotionProperties_GetMaxLinearVelocity;
    pub const SetMaxLinearVelocity = __root.JPC_MotionProperties_SetMaxLinearVelocity;
    pub const GetMaxAngularVelocity = __root.JPC_MotionProperties_GetMaxAngularVelocity;
    pub const SetMaxAngularVelocity = __root.JPC_MotionProperties_SetMaxAngularVelocity;
};
pub const JPC_MotionProperties = struct_JPC_MotionProperties;
pub const struct_JPC_CollisionGroup = extern struct {
    filter: ?*const JPC_GroupFilter = null,
    group_id: JPC_CollisionGroupID = 0,
    sub_group_id: JPC_CollisionSubGroupID = 0,
};
pub const JPC_CollisionGroup = struct_JPC_CollisionGroup;
pub const struct_JPC_BodyCreationSettings = extern struct {
    position: [4]JPC_Real = @import("std").mem.zeroes([4]JPC_Real),
    rotation: [4]f32 = @import("std").mem.zeroes([4]f32),
    linear_velocity: [4]f32 = @import("std").mem.zeroes([4]f32),
    angular_velocity: [4]f32 = @import("std").mem.zeroes([4]f32),
    user_data: u64 = 0,
    object_layer: JPC_ObjectLayer = 0,
    collision_group: JPC_CollisionGroup = @import("std").mem.zeroes(JPC_CollisionGroup),
    motion_type: JPC_MotionType = 0,
    allowed_DOFs: JPC_AllowedDOFs = 0,
    allow_dynamic_or_kinematic: bool = false,
    is_sensor: bool = false,
    collide_kinematic_vs_non_dynamic: bool = false,
    use_manifold_reduction: bool = false,
    apply_gyroscopic_force: bool = false,
    motion_quality: JPC_MotionQuality = 0,
    enhanced_internal_edge_removal: bool = false,
    allow_sleeping: bool = false,
    friction: f32 = 0,
    restitution: f32 = 0,
    linear_damping: f32 = 0,
    angular_damping: f32 = 0,
    max_linear_velocity: f32 = 0,
    max_angular_velocity: f32 = 0,
    gravity_factor: f32 = 0,
    num_velocity_steps_override: u32 = 0,
    num_position_steps_override: u32 = 0,
    override_mass_properties: JPC_OverrideMassProperties = 0,
    inertia_multiplier: f32 = 0,
    mass_properties_override: JPC_MassProperties = @import("std").mem.zeroes(JPC_MassProperties),
    reserved: ?*const anyopaque = null,
    shape: ?*const JPC_Shape = null,
    pub const JPC_BodyCreationSettings_SetDefault = __root.JPC_BodyCreationSettings_SetDefault;
    pub const JPC_BodyCreationSettings_Set = __root.JPC_BodyCreationSettings_Set;
    pub const SetDefault = __root.JPC_BodyCreationSettings_SetDefault;
    pub const Set = __root.JPC_BodyCreationSettings_Set;
};
pub const JPC_BodyCreationSettings = struct_JPC_BodyCreationSettings;
pub const struct_JPC_Body = extern struct {
    position: [4]JPC_Real align(16) = @import("std").mem.zeroes([4]JPC_Real),
    rotation: [4]f32 = @import("std").mem.zeroes([4]f32),
    bounds_min: [4]f32 = @import("std").mem.zeroes([4]f32),
    bounds_max: [4]f32 = @import("std").mem.zeroes([4]f32),
    shape: ?*const JPC_Shape = null,
    motion_properties: [*c]JPC_MotionProperties = null,
    user_data: u64 = 0,
    collision_group: JPC_CollisionGroup = @import("std").mem.zeroes(JPC_CollisionGroup),
    friction: f32 = 0,
    restitution: f32 = 0,
    id: JPC_BodyID = @import("std").mem.zeroes(JPC_BodyID),
    object_layer: JPC_ObjectLayer = 0,
    body_type: JPC_BodyType = 0,
    broad_phase_layer: JPC_BroadPhaseLayer = 0,
    motion_type: JPC_MotionType = 0,
    flags: u8 = 0,
    pub const JPC_Body_GetID = __root.JPC_Body_GetID;
    pub const JPC_Body_IsActive = __root.JPC_Body_IsActive;
    pub const JPC_Body_IsStatic = __root.JPC_Body_IsStatic;
    pub const JPC_Body_IsKinematic = __root.JPC_Body_IsKinematic;
    pub const JPC_Body_IsDynamic = __root.JPC_Body_IsDynamic;
    pub const JPC_Body_CanBeKinematicOrDynamic = __root.JPC_Body_CanBeKinematicOrDynamic;
    pub const JPC_Body_SetIsSensor = __root.JPC_Body_SetIsSensor;
    pub const JPC_Body_IsSensor = __root.JPC_Body_IsSensor;
    pub const JPC_Body_GetMotionType = __root.JPC_Body_GetMotionType;
    pub const JPC_Body_SetMotionType = __root.JPC_Body_SetMotionType;
    pub const JPC_Body_GetBroadPhaseLayer = __root.JPC_Body_GetBroadPhaseLayer;
    pub const JPC_Body_GetObjectLayer = __root.JPC_Body_GetObjectLayer;
    pub const JPC_Body_GetCollisionGroup = __root.JPC_Body_GetCollisionGroup;
    pub const JPC_Body_SetCollisionGroup = __root.JPC_Body_SetCollisionGroup;
    pub const JPC_Body_GetAllowSleeping = __root.JPC_Body_GetAllowSleeping;
    pub const JPC_Body_SetAllowSleeping = __root.JPC_Body_SetAllowSleeping;
    pub const JPC_Body_GetFriction = __root.JPC_Body_GetFriction;
    pub const JPC_Body_SetFriction = __root.JPC_Body_SetFriction;
    pub const JPC_Body_GetRestitution = __root.JPC_Body_GetRestitution;
    pub const JPC_Body_SetRestitution = __root.JPC_Body_SetRestitution;
    pub const JPC_Body_GetLinearVelocity = __root.JPC_Body_GetLinearVelocity;
    pub const JPC_Body_SetLinearVelocity = __root.JPC_Body_SetLinearVelocity;
    pub const JPC_Body_SetLinearVelocityClamped = __root.JPC_Body_SetLinearVelocityClamped;
    pub const JPC_Body_GetAngularVelocity = __root.JPC_Body_GetAngularVelocity;
    pub const JPC_Body_SetAngularVelocity = __root.JPC_Body_SetAngularVelocity;
    pub const JPC_Body_SetAngularVelocityClamped = __root.JPC_Body_SetAngularVelocityClamped;
    pub const JPC_Body_GetPointVelocityCOM = __root.JPC_Body_GetPointVelocityCOM;
    pub const JPC_Body_GetPointVelocity = __root.JPC_Body_GetPointVelocity;
    pub const JPC_Body_AddForce = __root.JPC_Body_AddForce;
    pub const JPC_Body_AddForceAtPosition = __root.JPC_Body_AddForceAtPosition;
    pub const JPC_Body_AddTorque = __root.JPC_Body_AddTorque;
    pub const JPC_Body_GetInverseInertia = __root.JPC_Body_GetInverseInertia;
    pub const JPC_Body_AddImpulse = __root.JPC_Body_AddImpulse;
    pub const JPC_Body_AddImpulseAtPosition = __root.JPC_Body_AddImpulseAtPosition;
    pub const JPC_Body_AddAngularImpulse = __root.JPC_Body_AddAngularImpulse;
    pub const JPC_Body_MoveKinematic = __root.JPC_Body_MoveKinematic;
    pub const JPC_Body_ApplyBuoyancyImpulse = __root.JPC_Body_ApplyBuoyancyImpulse;
    pub const JPC_Body_IsInBroadPhase = __root.JPC_Body_IsInBroadPhase;
    pub const JPC_Body_IsCollisionCacheInvalid = __root.JPC_Body_IsCollisionCacheInvalid;
    pub const JPC_Body_GetShape = __root.JPC_Body_GetShape;
    pub const JPC_Body_GetPosition = __root.JPC_Body_GetPosition;
    pub const JPC_Body_GetRotation = __root.JPC_Body_GetRotation;
    pub const JPC_Body_GetWorldTransform = __root.JPC_Body_GetWorldTransform;
    pub const JPC_Body_GetCenterOfMassPosition = __root.JPC_Body_GetCenterOfMassPosition;
    pub const JPC_Body_GetCenterOfMassTransform = __root.JPC_Body_GetCenterOfMassTransform;
    pub const JPC_Body_GetInverseCenterOfMassTransform = __root.JPC_Body_GetInverseCenterOfMassTransform;
    pub const JPC_Body_GetWorldSpaceBounds = __root.JPC_Body_GetWorldSpaceBounds;
    pub const JPC_Body_GetMotionProperties = __root.JPC_Body_GetMotionProperties;
    pub const JPC_Body_GetUserData = __root.JPC_Body_GetUserData;
    pub const JPC_Body_SetUserData = __root.JPC_Body_SetUserData;
    pub const JPC_Body_GetWorldSpaceSurfaceNormal = __root.JPC_Body_GetWorldSpaceSurfaceNormal;
    pub const GetID = __root.JPC_Body_GetID;
    pub const IsActive = __root.JPC_Body_IsActive;
    pub const IsStatic = __root.JPC_Body_IsStatic;
    pub const IsKinematic = __root.JPC_Body_IsKinematic;
    pub const IsDynamic = __root.JPC_Body_IsDynamic;
    pub const CanBeKinematicOrDynamic = __root.JPC_Body_CanBeKinematicOrDynamic;
    pub const SetIsSensor = __root.JPC_Body_SetIsSensor;
    pub const IsSensor = __root.JPC_Body_IsSensor;
    pub const GetMotionType = __root.JPC_Body_GetMotionType;
    pub const SetMotionType = __root.JPC_Body_SetMotionType;
    pub const GetBroadPhaseLayer = __root.JPC_Body_GetBroadPhaseLayer;
    pub const GetObjectLayer = __root.JPC_Body_GetObjectLayer;
    pub const GetCollisionGroup = __root.JPC_Body_GetCollisionGroup;
    pub const SetCollisionGroup = __root.JPC_Body_SetCollisionGroup;
    pub const GetAllowSleeping = __root.JPC_Body_GetAllowSleeping;
    pub const SetAllowSleeping = __root.JPC_Body_SetAllowSleeping;
    pub const GetFriction = __root.JPC_Body_GetFriction;
    pub const SetFriction = __root.JPC_Body_SetFriction;
    pub const GetRestitution = __root.JPC_Body_GetRestitution;
    pub const SetRestitution = __root.JPC_Body_SetRestitution;
    pub const GetLinearVelocity = __root.JPC_Body_GetLinearVelocity;
    pub const SetLinearVelocity = __root.JPC_Body_SetLinearVelocity;
    pub const SetLinearVelocityClamped = __root.JPC_Body_SetLinearVelocityClamped;
    pub const GetAngularVelocity = __root.JPC_Body_GetAngularVelocity;
    pub const SetAngularVelocity = __root.JPC_Body_SetAngularVelocity;
    pub const SetAngularVelocityClamped = __root.JPC_Body_SetAngularVelocityClamped;
    pub const GetPointVelocityCOM = __root.JPC_Body_GetPointVelocityCOM;
    pub const GetPointVelocity = __root.JPC_Body_GetPointVelocity;
    pub const AddForce = __root.JPC_Body_AddForce;
    pub const AddForceAtPosition = __root.JPC_Body_AddForceAtPosition;
    pub const AddTorque = __root.JPC_Body_AddTorque;
    pub const GetInverseInertia = __root.JPC_Body_GetInverseInertia;
    pub const AddImpulse = __root.JPC_Body_AddImpulse;
    pub const AddImpulseAtPosition = __root.JPC_Body_AddImpulseAtPosition;
    pub const AddAngularImpulse = __root.JPC_Body_AddAngularImpulse;
    pub const MoveKinematic = __root.JPC_Body_MoveKinematic;
    pub const ApplyBuoyancyImpulse = __root.JPC_Body_ApplyBuoyancyImpulse;
    pub const IsInBroadPhase = __root.JPC_Body_IsInBroadPhase;
    pub const IsCollisionCacheInvalid = __root.JPC_Body_IsCollisionCacheInvalid;
    pub const GetShape = __root.JPC_Body_GetShape;
    pub const GetPosition = __root.JPC_Body_GetPosition;
    pub const GetRotation = __root.JPC_Body_GetRotation;
    pub const GetWorldTransform = __root.JPC_Body_GetWorldTransform;
    pub const GetCenterOfMassPosition = __root.JPC_Body_GetCenterOfMassPosition;
    pub const GetCenterOfMassTransform = __root.JPC_Body_GetCenterOfMassTransform;
    pub const GetInverseCenterOfMassTransform = __root.JPC_Body_GetInverseCenterOfMassTransform;
    pub const GetWorldSpaceBounds = __root.JPC_Body_GetWorldSpaceBounds;
    pub const GetMotionProperties = __root.JPC_Body_GetMotionProperties;
    pub const GetUserData = __root.JPC_Body_GetUserData;
    pub const SetUserData = __root.JPC_Body_SetUserData;
    pub const GetWorldSpaceSurfaceNormal = __root.JPC_Body_GetWorldSpaceSurfaceNormal;
};
pub const JPC_Body = struct_JPC_Body;
const struct_unnamed_12 = extern struct {
    __vfptr_header: [1]?*const anyopaque = @import("std").mem.zeroes([1]?*const anyopaque),
    ref_count: u32 = 0,
};
pub const struct_JPC_CharacterBaseSettings = extern struct {
    unnamed_0: struct_unnamed_12 align(16) = @import("std").mem.zeroes(struct_unnamed_12),
    up: [4]f32 = @import("std").mem.zeroes([4]f32),
    supporting_volume: [4]f32 = @import("std").mem.zeroes([4]f32),
    max_slope_angle: f32 = 0,
    enhanced_internal_edge_removal: bool = false,
    shape: ?*const JPC_Shape = null,
};
pub const JPC_CharacterBaseSettings = struct_JPC_CharacterBaseSettings;
pub const struct_JPC_CharacterSettings = extern struct {
    base: JPC_CharacterBaseSettings = @import("std").mem.zeroes(JPC_CharacterBaseSettings),
    layer: JPC_ObjectLayer = 0,
    mass: f32 = 0,
    friction: f32 = 0,
    gravity_factor: f32 = 0,
    allowed_dofs: JPC_AllowedDOFs = 0,
    pub const JPC_CharacterSettings_Release = __root.JPC_CharacterSettings_Release;
    pub const JPC_CharacterSettings_AddRef = __root.JPC_CharacterSettings_AddRef;
    pub const JPC_Character_Create = __root.JPC_Character_Create;
    pub const Release = __root.JPC_CharacterSettings_Release;
    pub const AddRef = __root.JPC_CharacterSettings_AddRef;
    pub const Create = __root.JPC_Character_Create;
};
pub const JPC_CharacterSettings = struct_JPC_CharacterSettings;
pub const struct_JPC_CharacterVirtualSettings = extern struct {
    base: JPC_CharacterBaseSettings = @import("std").mem.zeroes(JPC_CharacterBaseSettings),
    mass: f32 = 0,
    max_strength: f32 = 0,
    shape_offset: [4]f32 align(16) = @import("std").mem.zeroes([4]f32),
    back_face_mode: JPC_BackFaceMode = 0,
    predictive_contact_distance: f32 = 0,
    max_collision_iterations: u32 = 0,
    max_constraint_iterations: u32 = 0,
    min_time_remaining: f32 = 0,
    collision_tolerance: f32 = 0,
    character_padding: f32 = 0,
    max_num_hits: u32 = 0,
    hit_reduction_cos_max_angle: f32 = 0,
    penetration_recovery_speed: f32 = 0,
    inner_body_shape: ?*const JPC_Shape = null,
    inner_body_layer: JPC_ObjectLayer = 0,
    pub const JPC_CharacterVirtualSettings_Release = __root.JPC_CharacterVirtualSettings_Release;
    pub const JPC_CharacterVirtual_Create = __root.JPC_CharacterVirtual_Create;
    pub const Release = __root.JPC_CharacterVirtualSettings_Release;
    pub const Create = __root.JPC_CharacterVirtual_Create;
};
pub const JPC_CharacterVirtualSettings = struct_JPC_CharacterVirtualSettings;
pub const struct_JPC_SubShapeIDCreator = extern struct {
    id: JPC_SubShapeID = @import("std").mem.zeroes(JPC_SubShapeID),
    current_bit: u32 = 0,
};
pub const JPC_SubShapeIDCreator = struct_JPC_SubShapeIDCreator;
const struct_unnamed_13 = extern struct {
    body_id: JPC_BodyID = @import("std").mem.zeroes(JPC_BodyID),
    sub_shape_id: JPC_SubShapeID = @import("std").mem.zeroes(JPC_SubShapeID),
};
const struct_unnamed_14 = extern struct {
    body_id: JPC_BodyID = @import("std").mem.zeroes(JPC_BodyID),
    sub_shape_id: JPC_SubShapeID = @import("std").mem.zeroes(JPC_SubShapeID),
};
pub const struct_JPC_SubShapeIDPair = extern struct {
    first: struct_unnamed_13 = @import("std").mem.zeroes(struct_unnamed_13),
    second: struct_unnamed_14 = @import("std").mem.zeroes(struct_unnamed_14),
};
pub const JPC_SubShapeIDPair = struct_JPC_SubShapeIDPair;
const struct_unnamed_15 = extern struct {
    num_points: u32 align(16) = 0,
    points: [64][4]f32 align(16) = @import("std").mem.zeroes([64][4]f32),
};
const struct_unnamed_16 = extern struct {
    num_points: u32 align(16) = 0,
    points: [64][4]f32 align(16) = @import("std").mem.zeroes([64][4]f32),
};
pub const struct_JPC_ContactManifold = extern struct {
    base_offset: [4]JPC_Real = @import("std").mem.zeroes([4]JPC_Real),
    normal: [4]f32 = @import("std").mem.zeroes([4]f32),
    penetration_depth: f32 = 0,
    shape1_sub_shape_id: JPC_SubShapeID = @import("std").mem.zeroes(JPC_SubShapeID),
    shape2_sub_shape_id: JPC_SubShapeID = @import("std").mem.zeroes(JPC_SubShapeID),
    shape1_relative_contact: struct_unnamed_15 = @import("std").mem.zeroes(struct_unnamed_15),
    shape2_relative_contact: struct_unnamed_16 = @import("std").mem.zeroes(struct_unnamed_16),
};
pub const JPC_ContactManifold = struct_JPC_ContactManifold;
pub const struct_JPC_ContactSettings = extern struct {
    combined_friction: f32 align(16) = 0,
    combined_restitution: f32 = 0,
    inv_mass_scale_1: f32 = 0,
    inv_inertia_scale_1: f32 = 0,
    inv_mass_scale_2: f32 = 0,
    inv_inertia_scale_2: f32 = 0,
    is_sensor: bool = false,
    relative_linear_surface_velocity: [4]f32 align(16) = @import("std").mem.zeroes([4]f32),
    relative_angular_surface_velocity: [4]f32 = @import("std").mem.zeroes([4]f32),
};
pub const JPC_ContactSettings = struct_JPC_ContactSettings;
const struct_unnamed_17 = extern struct {
    num_points: u32 align(16) = 0,
    points: [32][4]f32 align(16) = @import("std").mem.zeroes([32][4]f32),
};
const struct_unnamed_18 = extern struct {
    num_points: u32 align(16) = 0,
    points: [32][4]f32 align(16) = @import("std").mem.zeroes([32][4]f32),
};
pub const struct_JPC_CollideShapeResult = extern struct {
    shape1_contact_point: [4]f32 = @import("std").mem.zeroes([4]f32),
    shape2_contact_point: [4]f32 = @import("std").mem.zeroes([4]f32),
    penetration_axis: [4]f32 = @import("std").mem.zeroes([4]f32),
    penetration_depth: f32 = 0,
    shape1_sub_shape_id: JPC_SubShapeID = @import("std").mem.zeroes(JPC_SubShapeID),
    shape2_sub_shape_id: JPC_SubShapeID = @import("std").mem.zeroes(JPC_SubShapeID),
    body2_id: JPC_BodyID = @import("std").mem.zeroes(JPC_BodyID),
    shape1_face: struct_unnamed_17 = @import("std").mem.zeroes(struct_unnamed_17),
    shape2_face: struct_unnamed_18 = @import("std").mem.zeroes(struct_unnamed_18),
};
pub const JPC_CollideShapeResult = struct_JPC_CollideShapeResult;
pub const struct_JPC_TransformedShape = extern struct {
    shape_position_com: [4]JPC_Real align(16) = @import("std").mem.zeroes([4]JPC_Real),
    shape_rotation: [4]f32 = @import("std").mem.zeroes([4]f32),
    shape: ?*const JPC_Shape = null,
    shape_scale: [3]f32 = @import("std").mem.zeroes([3]f32),
    body_id: JPC_BodyID = @import("std").mem.zeroes(JPC_BodyID),
    sub_shape_id_creator: JPC_SubShapeIDCreator = @import("std").mem.zeroes(JPC_SubShapeIDCreator),
};
pub const JPC_TransformedShape = struct_JPC_TransformedShape;
pub const struct_JPC_BodyLockRead = extern struct {
    lock_interface: ?*const JPC_BodyLockInterface = null,
    mutex: ?*JPC_SharedMutex = null,
    body: [*c]const JPC_Body = null,
};
pub const JPC_BodyLockRead = struct_JPC_BodyLockRead;
pub const struct_JPC_BodyLockWrite = extern struct {
    lock_interface: ?*const JPC_BodyLockInterface = null,
    mutex: ?*JPC_SharedMutex = null,
    body: [*c]JPC_Body = null,
};
pub const JPC_BodyLockWrite = struct_JPC_BodyLockWrite;
pub const struct_JPC_RayCast = extern struct {
    origin: [4]f32 align(16) = @import("std").mem.zeroes([4]f32),
    direction: [4]f32 = @import("std").mem.zeroes([4]f32),
};
pub const JPC_RayCast = struct_JPC_RayCast;
pub const struct_JPC_RRayCast = extern struct {
    origin: [4]JPC_Real align(16) = @import("std").mem.zeroes([4]JPC_Real),
    direction: [4]f32 = @import("std").mem.zeroes([4]f32),
};
pub const JPC_RRayCast = struct_JPC_RRayCast;
pub const struct_JPC_RayCastResult = extern struct {
    body_id: JPC_BodyID = @import("std").mem.zeroes(JPC_BodyID),
    fraction: f32 = 0,
    sub_shape_id: JPC_SubShapeID = @import("std").mem.zeroes(JPC_SubShapeID),
};
pub const JPC_RayCastResult = struct_JPC_RayCastResult;
pub const struct_JPC_RayCastSettings = extern struct {
    back_face_mode_triangles: JPC_BackFaceMode = 0,
    back_face_mode_convex: JPC_BackFaceMode = 0,
    treat_convex_as_solid: bool = false,
};
pub const JPC_RayCastSettings = struct_JPC_RayCastSettings;
pub const struct_JPC_AABox = extern struct {
    min: [3]f32 align(16) = @import("std").mem.zeroes([3]f32),
    max: [3]f32 align(16) = @import("std").mem.zeroes([3]f32),
};
pub const JPC_AABox = struct_JPC_AABox;
pub const struct_JPC_RMatrix = extern struct {
    column_0: [4]f32 align(16) = @import("std").mem.zeroes([4]f32),
    column_1: [4]f32 = @import("std").mem.zeroes([4]f32),
    column_2: [4]f32 = @import("std").mem.zeroes([4]f32),
    column_3: [4]JPC_Real = @import("std").mem.zeroes([4]JPC_Real),
};
pub const JPC_RMatrix = struct_JPC_RMatrix;
pub const struct_JPC_Shape_SupportingFace = extern struct {
    num_points: u32 align(16) = 0,
    points: [32][4]f32 align(16) = @import("std").mem.zeroes([32][4]f32),
};
pub const JPC_Shape_SupportingFace = struct_JPC_Shape_SupportingFace;
pub const struct_JPC_CharacterVirtual_ExtendedUpdateSettings = extern struct {
    stick_to_floor_step_down: [4]f32 align(16) = @import("std").mem.zeroes([4]f32),
    walk_stairs_step_up: [4]f32 = @import("std").mem.zeroes([4]f32),
    walk_stairs_min_step_forward: f32 = 0,
    walk_stairs_step_forward_test: f32 = 0,
    walk_stairs_cos_angle_forward_contact: f32 = 0,
    walk_stairs_step_down_extra: [4]f32 align(16) = @import("std").mem.zeroes([4]f32),
};
pub const JPC_CharacterVirtual_ExtendedUpdateSettings = struct_JPC_CharacterVirtual_ExtendedUpdateSettings;
pub const struct_JPC_StreamOutVTable = extern struct {
    __vtable_header: [2]?*const anyopaque = @import("std").mem.zeroes([2]?*const anyopaque),
    WriteBytes: ?*const fn (in_self: ?*anyopaque, in_data: ?*const anyopaque, in_num_bytes: usize) callconv(.c) void = null,
    IsFailed: ?*const fn (in_self: ?*const anyopaque) callconv(.c) bool = null,
};
pub const JPC_StreamOutVTable = struct_JPC_StreamOutVTable;
pub const struct_JPC_StreamInVTable = extern struct {
    __vtable_header: [2]?*const anyopaque = @import("std").mem.zeroes([2]?*const anyopaque),
    ReadBytes: ?*const fn (in_self: ?*anyopaque, out_data: ?*anyopaque, in_num_bytes: usize) callconv(.c) void = null,
    IsEOF: ?*const fn (in_self: ?*const anyopaque) callconv(.c) bool = null,
    IsFailed: ?*const fn (in_self: ?*const anyopaque) callconv(.c) bool = null,
};
pub const JPC_StreamInVTable = struct_JPC_StreamInVTable;
pub const struct_JPC_BroadPhaseLayerInterfaceVTable = extern struct {
    __vtable_header: [2]?*const anyopaque = @import("std").mem.zeroes([2]?*const anyopaque),
    GetNumBroadPhaseLayers: ?*const fn (in_self: ?*const anyopaque) callconv(.c) u32 = null,
    GetBroadPhaseLayer: ?*const fn (in_self: ?*const anyopaque, in_layer: JPC_ObjectLayer) callconv(.c) JPC_BroadPhaseLayer = null,
};
pub const JPC_BroadPhaseLayerInterfaceVTable = struct_JPC_BroadPhaseLayerInterfaceVTable;
pub const struct_JPC_ObjectVsBroadPhaseLayerFilterVTable = extern struct {
    __vtable_header: [2]?*const anyopaque = @import("std").mem.zeroes([2]?*const anyopaque),
    ShouldCollide: ?*const fn (in_self: ?*const anyopaque, in_layer1: JPC_ObjectLayer, in_layer2: JPC_BroadPhaseLayer) callconv(.c) bool = null,
};
pub const JPC_ObjectVsBroadPhaseLayerFilterVTable = struct_JPC_ObjectVsBroadPhaseLayerFilterVTable;
pub const struct_JPC_BroadPhaseLayerFilterVTable = extern struct {
    __vtable_header: [2]?*const anyopaque = @import("std").mem.zeroes([2]?*const anyopaque),
    ShouldCollide: ?*const fn (in_self: ?*const anyopaque, in_layer: JPC_BroadPhaseLayer) callconv(.c) bool = null,
};
pub const JPC_BroadPhaseLayerFilterVTable = struct_JPC_BroadPhaseLayerFilterVTable;
pub const struct_JPC_ObjectLayerPairFilterVTable = extern struct {
    __vtable_header: [2]?*const anyopaque = @import("std").mem.zeroes([2]?*const anyopaque),
    ShouldCollide: ?*const fn (in_self: ?*const anyopaque, in_layer1: JPC_ObjectLayer, in_layer2: JPC_ObjectLayer) callconv(.c) bool = null,
};
pub const JPC_ObjectLayerPairFilterVTable = struct_JPC_ObjectLayerPairFilterVTable;
pub const struct_JPC_ObjectLayerFilterVTable = extern struct {
    __vtable_header: [2]?*const anyopaque = @import("std").mem.zeroes([2]?*const anyopaque),
    ShouldCollide: ?*const fn (in_self: ?*const anyopaque, in_layer: JPC_ObjectLayer) callconv(.c) bool = null,
};
pub const JPC_ObjectLayerFilterVTable = struct_JPC_ObjectLayerFilterVTable;
pub const struct_JPC_BodyActivationListenerVTable = extern struct {
    __vtable_header: [2]?*const anyopaque = @import("std").mem.zeroes([2]?*const anyopaque),
    OnBodyActivated: ?*const fn (in_self: ?*anyopaque, in_body_id: [*c]const JPC_BodyID, in_user_data: u64) callconv(.c) void = null,
    OnBodyDeactivated: ?*const fn (in_self: ?*anyopaque, in_body_id: [*c]const JPC_BodyID, in_user_data: u64) callconv(.c) void = null,
};
pub const JPC_BodyActivationListenerVTable = struct_JPC_BodyActivationListenerVTable;
pub const struct_JPC_BodyFilterVTable = extern struct {
    __vtable_header: [2]?*const anyopaque = @import("std").mem.zeroes([2]?*const anyopaque),
    ShouldCollide: ?*const fn (in_self: ?*const anyopaque, in_body_id: [*c]const JPC_BodyID) callconv(.c) bool = null,
    ShouldCollideLocked: ?*const fn (in_self: ?*const anyopaque, in_body: [*c]const JPC_Body) callconv(.c) bool = null,
};
pub const JPC_BodyFilterVTable = struct_JPC_BodyFilterVTable;
pub const struct_JPC_ShapeFilterVTable = extern struct {
    __vtable_header: [2]?*const anyopaque = @import("std").mem.zeroes([2]?*const anyopaque),
    ShouldCollide: ?*const fn (in_self: ?*const anyopaque, in_shape: ?*const JPC_Shape, in_sub_shape_id: [*c]const JPC_SubShapeID) callconv(.c) bool = null,
    PairShouldCollide: ?*const fn (in_self: ?*const anyopaque, in_shape1: ?*const JPC_Shape, in_sub_shape_id1: [*c]const JPC_SubShapeID, in_shape2: ?*const JPC_Shape, in_sub_shape_id2: [*c]const JPC_SubShapeID) callconv(.c) bool = null,
    bodyId2: u32 = 0,
};
pub const JPC_ShapeFilterVTable = struct_JPC_ShapeFilterVTable;
pub const struct_JPC_PhysicsStepListenerContext = extern struct {
    delta_time: f32 = 0,
    is_first_step: bool = false,
    is_last_step: bool = false,
    physics_system: ?*JPC_PhysicsSystem = null,
};
pub const JPC_PhysicsStepListenerContext = struct_JPC_PhysicsStepListenerContext;
pub const struct_JPC_PhysicsStepListenerVTable = extern struct {
    __vtable_header: [2]?*const anyopaque = @import("std").mem.zeroes([2]?*const anyopaque),
    OnStep: ?*const fn ([*c]JPC_PhysicsStepListenerContext) callconv(.c) void = null,
};
pub const JPC_PhysicsStepListener = struct_JPC_PhysicsStepListenerVTable;
pub const struct_JPC_CharacterContactListenerVTable = extern struct {
    __vtable_header: [2]?*const anyopaque = @import("std").mem.zeroes([2]?*const anyopaque),
    OnAdjustBodyVelocity: ?*const fn (in_self: ?*anyopaque, in_character: ?*const JPC_CharacterVirtual, in_body2: [*c]const JPC_Body, io_linear_velocity: [*c]const f32, io_angular_velocity: [*c]const f32) callconv(.c) void = null,
    OnContactValidate: ?*const fn (in_self: ?*anyopaque, in_character: ?*const JPC_CharacterVirtual, in_body2: [*c]const JPC_Body, sub_shape_id: [*c]const JPC_SubShapeID) callconv(.c) bool = null,
    OnCharacterContactValidate: ?*const fn (in_self: ?*anyopaque, in_character: ?*const JPC_CharacterVirtual, in_other_character: ?*const JPC_CharacterVirtual, sub_shape_id: [*c]const JPC_SubShapeID) callconv(.c) bool = null,
    OnContactAdded: ?*const fn (in_self: ?*anyopaque, in_character: ?*const JPC_CharacterVirtual, in_body2: [*c]const JPC_Body, sub_shape_id: [*c]const JPC_SubShapeID, contact_position: [*c]const JPC_Real, contact_normal: [*c]const f32, io_settings: ?*JPC_CharacterContactSettings) callconv(.c) void = null,
    OnContactPersisted: ?*const fn (in_self: ?*anyopaque, in_character: ?*const JPC_CharacterVirtual, in_body2: [*c]const JPC_Body, sub_shape_id: [*c]const JPC_SubShapeID, contact_position: [*c]const JPC_Real, contact_normal: [*c]const f32, io_settings: ?*JPC_CharacterContactSettings) callconv(.c) void = null,
    OnContactRemoved: ?*const fn (in_self: ?*anyopaque, in_character: ?*const JPC_CharacterVirtual, in_body2: [*c]const JPC_Body, sub_shape_id: [*c]const JPC_SubShapeID) callconv(.c) void = null,
    OnCharacterContactAdded: ?*const fn (in_self: ?*anyopaque, in_character: ?*const JPC_CharacterVirtual, in_other_character: ?*const JPC_CharacterVirtual, sub_shape_id: [*c]const JPC_SubShapeID, contact_position: [*c]const JPC_Real, contact_normal: [*c]const f32, io_settings: ?*JPC_CharacterContactSettings) callconv(.c) void = null,
    OnCharacterContactPersisted: ?*const fn (in_self: ?*anyopaque, in_character: ?*const JPC_CharacterVirtual, in_other_character: ?*const JPC_CharacterVirtual, sub_shape_id: [*c]const JPC_SubShapeID, contact_position: [*c]const JPC_Real, contact_normal: [*c]const f32, io_settings: ?*JPC_CharacterContactSettings) callconv(.c) void = null,
    OnCharacterContactRemoved: ?*const fn (in_self: ?*anyopaque, in_character: ?*const JPC_CharacterVirtual, in_other_character: ?*const JPC_CharacterVirtual, sub_shape_id: [*c]const JPC_SubShapeID) callconv(.c) void = null,
    OnContactSolve: ?*const fn (in_self: ?*anyopaque, in_character: ?*const JPC_CharacterVirtual, in_body2: [*c]const JPC_Body, sub_shape_id: [*c]const JPC_SubShapeID, contact_position: [*c]const JPC_Real, contact_normal: [*c]const f32, contact_velocity: [*c]const f32, contact_material: ?*const JPC_PhysicsMaterial, character_velocity_in: [*c]const f32, character_velocity_out: [*c]f32) callconv(.c) void = null,
    OnCharacterContactSolve: ?*const fn (in_self: ?*anyopaque, in_character: ?*const JPC_CharacterVirtual, in_other_character: ?*const JPC_CharacterVirtual, sub_shape_id: [*c]const JPC_SubShapeID, contact_position: [*c]const JPC_Real, contact_normal: [*c]const f32, contact_velocity: [*c]const f32, contact_material: ?*const JPC_PhysicsMaterial, character_velocity_in: [*c]const f32, character_velocity_out: [*c]f32) callconv(.c) void = null,
};
pub const JPC_CharacterContactListenerVTable = struct_JPC_CharacterContactListenerVTable;
pub const struct_JPC_ContactListenerVTable = extern struct {
    OnContactValidate: ?*const fn (in_self: ?*anyopaque, in_body1: [*c]const JPC_Body, in_body2: [*c]const JPC_Body, in_base_offset: [*c]const JPC_Real, in_collision_result: [*c]const JPC_CollideShapeResult) callconv(.c) JPC_ValidateResult = null,
    OnContactAdded: ?*const fn (in_self: ?*anyopaque, in_body1: [*c]const JPC_Body, in_body2: [*c]const JPC_Body, in_manifold: [*c]const JPC_ContactManifold, io_settings: [*c]JPC_ContactSettings) callconv(.c) void = null,
    OnContactPersisted: ?*const fn (in_self: ?*anyopaque, in_body1: [*c]const JPC_Body, in_body2: [*c]const JPC_Body, in_manifold: [*c]const JPC_ContactManifold, io_settings: [*c]JPC_ContactSettings) callconv(.c) void = null,
    OnContactRemoved: ?*const fn (in_self: ?*anyopaque, in_sub_shape_pair: [*c]const JPC_SubShapeIDPair) callconv(.c) void = null,
};
pub const JPC_ContactListenerVTable = struct_JPC_ContactListenerVTable;
pub extern fn JPC_RegisterDefaultAllocator() void;
pub extern fn JPC_RegisterCustomAllocator(in_alloc: JPC_AllocateFunction, in_realloc: JPC_ReallocateFunction, in_free: JPC_FreeFunction, in_aligned_alloc: JPC_AlignedAllocateFunction, in_aligned_free: JPC_AlignedFreeFunction) void;
pub extern fn JPC_RegisterTrace(in_trace: JPC_TraceFunction) void;
pub extern fn JPC_RegisterAssertFailed(in_assert_failed: JPC_AssertFailedFunction) void;
pub extern fn JPC_CreateFactory() void;
pub extern fn JPC_DestroyFactory() void;
pub extern fn JPC_RegisterTypes() void;
pub extern fn JPC_BodyCreationSettings_SetDefault(out_settings: [*c]JPC_BodyCreationSettings) void;
pub extern fn JPC_BodyCreationSettings_Set(out_settings: [*c]JPC_BodyCreationSettings, in_shape: ?*const JPC_Shape, in_position: [*c]const JPC_Real, in_rotation: [*c]const f32, in_motion_type: JPC_MotionType, in_layer: JPC_ObjectLayer) void;
pub extern fn JPC_MotionProperties_GetMotionQuality(in_properties: [*c]const JPC_MotionProperties) JPC_MotionQuality;
pub extern fn JPC_MotionProperties_GetLinearVelocity(in_properties: [*c]const JPC_MotionProperties, out_linear_velocity: [*c]f32) void;
pub extern fn JPC_MotionProperties_SetLinearVelocity(in_properties: [*c]JPC_MotionProperties, in_linear_velocity: [*c]const f32) void;
pub extern fn JPC_MotionProperties_SetLinearVelocityClamped(in_properties: [*c]JPC_MotionProperties, in_linear_velocity: [*c]const f32) void;
pub extern fn JPC_MotionProperties_GetAngularVelocity(in_properties: [*c]const JPC_MotionProperties, out_angular_velocity: [*c]f32) void;
pub extern fn JPC_MotionProperties_SetAngularVelocity(in_properties: [*c]JPC_MotionProperties, in_angular_velocity: [*c]const f32) void;
pub extern fn JPC_MotionProperties_SetAngularVelocityClamped(in_properties: [*c]JPC_MotionProperties, in_angular_velocity: [*c]const f32) void;
pub extern fn JPC_MotionProperties_MoveKinematic(in_properties: [*c]JPC_MotionProperties, in_delta_position: [*c]const f32, in_delta_rotation: [*c]const f32, in_delta_time: f32) void;
pub extern fn JPC_MotionProperties_ClampLinearVelocity(in_properties: [*c]JPC_MotionProperties) void;
pub extern fn JPC_MotionProperties_ClampAngularVelocity(in_properties: [*c]JPC_MotionProperties) void;
pub extern fn JPC_MotionProperties_GetLinearDamping(in_properties: [*c]const JPC_MotionProperties) f32;
pub extern fn JPC_MotionProperties_SetLinearDamping(in_properties: [*c]JPC_MotionProperties, in_linear_damping: f32) void;
pub extern fn JPC_MotionProperties_GetAngularDamping(in_properties: [*c]const JPC_MotionProperties) f32;
pub extern fn JPC_MotionProperties_SetAngularDamping(in_properties: [*c]JPC_MotionProperties, in_angular_damping: f32) void;
pub extern fn JPC_MotionProperties_GetGravityFactor(in_properties: [*c]const JPC_MotionProperties) f32;
pub extern fn JPC_MotionProperties_SetGravityFactor(in_properties: [*c]JPC_MotionProperties, in_gravity_factor: f32) void;
pub extern fn JPC_MotionProperties_SetMassProperties(in_properties: [*c]JPC_MotionProperties, in_allowed_DOFs: JPC_AllowedDOFs, in_mass_properties: [*c]const JPC_MassProperties) void;
pub extern fn JPC_MotionProperties_GetInverseMass(in_properties: [*c]const JPC_MotionProperties) f32;
pub extern fn JPC_MotionProperties_SetInverseMass(in_properties: [*c]JPC_MotionProperties, in_inv_mass: f32) void;
pub extern fn JPC_MotionProperties_GetInverseInertiaDiagonal(in_properties: [*c]const JPC_MotionProperties, out_inverse_inertia_diagonal: [*c]f32) void;
pub extern fn JPC_MotionProperties_GetInertiaRotation(in_properties: [*c]const JPC_MotionProperties, out_inertia_rotation: [*c]f32) void;
pub extern fn JPC_MotionProperties_SetInverseInertia(in_properties: [*c]JPC_MotionProperties, in_diagonal: [*c]const f32, in_rotation: [*c]const f32) void;
pub extern fn JPC_MotionProperties_GetLocalSpaceInverseInertia(in_properties: [*c]const JPC_MotionProperties, out_matrix: [*c]f32) void;
pub extern fn JPC_MotionProperties_GetInverseInertiaForRotation(in_properties: [*c]const JPC_MotionProperties, in_rotation_matrix: [*c]const f32, out_matrix: [*c]f32) void;
pub extern fn JPC_MotionProperties_MultiplyWorldSpaceInverseInertiaByVector(in_properties: [*c]const JPC_MotionProperties, in_body_rotation: [*c]const f32, in_vector: [*c]const f32, out_vector: [*c]f32) void;
pub extern fn JPC_MotionProperties_GetPointVelocityCOM(in_properties: [*c]const JPC_MotionProperties, in_point_relative_to_com: [*c]const f32, out_point: [*c]f32) void;
pub extern fn JPC_MotionProperties_GetMaxLinearVelocity(in_properties: [*c]const JPC_MotionProperties) f32;
pub extern fn JPC_MotionProperties_SetMaxLinearVelocity(in_properties: [*c]JPC_MotionProperties, in_max_linear_velocity: f32) void;
pub extern fn JPC_MotionProperties_GetMaxAngularVelocity(in_properties: [*c]const JPC_MotionProperties) f32;
pub extern fn JPC_MotionProperties_SetMaxAngularVelocity(in_properties: [*c]JPC_MotionProperties, in_max_angular_velocity: f32) void;
pub extern fn JPC_TempAllocator_Create(in_size: u32) ?*JPC_TempAllocator;
pub extern fn JPC_TempAllocator_Destroy(in_allocator: ?*JPC_TempAllocator) void;
pub extern fn JPC_JobSystem_Create(in_max_jobs: u32, in_max_barriers: u32, in_num_threads: c_int) ?*JPC_JobSystem;
pub extern fn JPC_JobSystem_Destroy(in_job_system: ?*JPC_JobSystem) void;
pub extern fn JPC_PhysicsSystem_Create(in_max_bodies: u32, in_num_body_mutexes: u32, in_max_body_pairs: u32, in_max_contact_constraints: u32, in_broad_phase_layer_interface: ?*const anyopaque, in_object_vs_broad_phase_layer_filter: ?*const anyopaque, in_object_layer_pair_filter: ?*const anyopaque) ?*JPC_PhysicsSystem;
pub extern fn JPC_PhysicsSystem_Destroy(in_physics_system: ?*JPC_PhysicsSystem) void;
pub extern fn JPC_PhysicsSystem_SetBodyActivationListener(in_physics_system: ?*JPC_PhysicsSystem, in_listener: ?*anyopaque) void;
pub extern fn JPC_PhysicsSystem_GetBodyActivationListener(in_physics_system: ?*const JPC_PhysicsSystem) ?*anyopaque;
pub extern fn JPC_PhysicsSystem_SetContactListener(in_physics_system: ?*JPC_PhysicsSystem, in_listener: ?*anyopaque) void;
pub extern fn JPC_PhysicsSystem_GetContactListener(in_physics_system: ?*const JPC_PhysicsSystem) ?*anyopaque;
pub extern fn JPC_PhysicsSystem_GetNumBodies(in_physics_system: ?*const JPC_PhysicsSystem) u32;
pub extern fn JPC_PhysicsSystem_GetNumActiveBodies(in_physics_system: ?*const JPC_PhysicsSystem, in_type: JPC_BodyType) u32;
pub extern fn JPC_PhysicsSystem_GetMaxBodies(in_physics_system: ?*const JPC_PhysicsSystem) u32;
pub extern fn JPC_PhysicsSystem_GetGravity(in_physics_system: ?*const JPC_PhysicsSystem, out_gravity: [*c]f32) void;
pub extern fn JPC_PhysicsSystem_SetGravity(in_physics_system: ?*JPC_PhysicsSystem, in_gravity: [*c]const f32) void;
pub extern fn JPC_PhysicsSystem_GetBodyInterface(in_physics_system: ?*JPC_PhysicsSystem) ?*JPC_BodyInterface;
pub extern fn JPC_PhysicsSystem_GetBodyInterfaceNoLock(in_physics_system: ?*JPC_PhysicsSystem) ?*JPC_BodyInterface;
pub extern fn JPC_PhysicsSystem_OptimizeBroadPhase(in_physics_system: ?*JPC_PhysicsSystem) void;
pub extern fn JPC_PhysicsSystem_AddStepListener(in_physics_system: ?*JPC_PhysicsSystem, in_listener: ?*anyopaque) void;
pub extern fn JPC_PhysicsSystem_RemoveStepListener(in_physics_system: ?*JPC_PhysicsSystem, in_listener: ?*anyopaque) void;
pub extern fn JPC_PhysicsSystem_AddConstraint(in_physics_system: ?*JPC_PhysicsSystem, in_constraint: ?*JPC_Constraint) void;
pub extern fn JPC_PhysicsSystem_RemoveConstraint(in_physics_system: ?*JPC_PhysicsSystem, in_constraint: ?*JPC_Constraint) void;
pub extern fn JPC_PhysicsSystem_Update(in_physics_system: ?*JPC_PhysicsSystem, in_delta_time: f32, in_collision_steps: c_int, in_temp_allocator: ?*JPC_TempAllocator, in_job_system: ?*JPC_JobSystem) JPC_PhysicsUpdateError;
pub extern fn JPC_PhysicsSystem_GetBodyLockInterface(in_physics_system: ?*const JPC_PhysicsSystem) ?*const JPC_BodyLockInterface;
pub extern fn JPC_PhysicsSystem_GetBodyLockInterfaceNoLock(in_physics_system: ?*const JPC_PhysicsSystem) ?*const JPC_BodyLockInterface;
pub extern fn JPC_PhysicsSystem_GetNarrowPhaseQuery(in_physics_system: ?*const JPC_PhysicsSystem) ?*const JPC_NarrowPhaseQuery;
pub extern fn JPC_PhysicsSystem_GetNarrowPhaseQueryNoLock(in_physics_system: ?*const JPC_PhysicsSystem) ?*const JPC_NarrowPhaseQuery;
pub extern fn JPC_PhysicsSystem_GetBodyIDs(in_physics_system: ?*const JPC_PhysicsSystem, in_max_body_ids: u32, out_num_body_ids: [*c]u32, out_body_ids: [*c]JPC_BodyID) void;
pub extern fn JPC_PhysicsSystem_GetActiveBodyIDs(in_physics_system: ?*const JPC_PhysicsSystem, in_max_body_ids: u32, out_num_body_ids: [*c]u32, out_body_ids: [*c]JPC_BodyID) void;
pub extern fn JPC_PhysicsSystem_GetBodiesUnsafe(in_physics_system: ?*JPC_PhysicsSystem) [*c][*c]JPC_Body;
pub extern fn JPC_BodyLockInterface_LockRead(in_lock_interface: ?*const JPC_BodyLockInterface, in_body_id: JPC_BodyID, out_lock: [*c]JPC_BodyLockRead) void;
pub extern fn JPC_BodyLockInterface_UnlockRead(in_lock_interface: ?*const JPC_BodyLockInterface, io_lock: [*c]JPC_BodyLockRead) void;
pub extern fn JPC_BodyLockInterface_LockWrite(in_lock_interface: ?*const JPC_BodyLockInterface, in_body_id: JPC_BodyID, out_lock: [*c]JPC_BodyLockWrite) void;
pub extern fn JPC_BodyLockInterface_UnlockWrite(in_lock_interface: ?*const JPC_BodyLockInterface, io_lock: [*c]JPC_BodyLockWrite) void;
pub extern fn JPC_NarrowPhaseQuery_CastRay(in_query: ?*const JPC_NarrowPhaseQuery, in_ray: [*c]const JPC_RRayCast, io_hit: [*c]JPC_RayCastResult, in_broad_phase_layer_filter: ?*const anyopaque, in_object_layer_filter: ?*const anyopaque, in_body_filter: ?*const anyopaque) bool;
pub extern fn JPC_ShapeSettings_AddRef(in_settings: ?*JPC_ShapeSettings) void;
pub extern fn JPC_ShapeSettings_Release(in_settings: ?*JPC_ShapeSettings) void;
pub extern fn JPC_ShapeSettings_GetRefCount(in_settings: ?*const JPC_ShapeSettings) u32;
pub extern fn JPC_ShapeSettings_CreateShape(in_settings: ?*const JPC_ShapeSettings) ?*JPC_Shape;
pub extern fn JPC_ShapeSettings_GetUserData(in_settings: ?*const JPC_ShapeSettings) u64;
pub extern fn JPC_ShapeSettings_SetUserData(in_settings: ?*JPC_ShapeSettings, in_user_data: u64) void;
pub extern fn JPC_ConvexShapeSettings_GetMaterial(in_settings: ?*const JPC_ConvexShapeSettings) ?*const JPC_PhysicsMaterial;
pub extern fn JPC_ConvexShapeSettings_SetMaterial(in_settings: ?*JPC_ConvexShapeSettings, in_material: ?*const JPC_PhysicsMaterial) void;
pub extern fn JPC_ConvexShapeSettings_GetDensity(in_settings: ?*const JPC_ConvexShapeSettings) f32;
pub extern fn JPC_ConvexShapeSettings_SetDensity(in_settings: ?*JPC_ConvexShapeSettings, in_density: f32) void;
pub extern fn JPC_BoxShapeSettings_Create(in_half_extent: [*c]const f32) ?*JPC_BoxShapeSettings;
pub extern fn JPC_BoxShapeSettings_GetHalfExtent(in_settings: ?*const JPC_BoxShapeSettings, out_half_extent: [*c]f32) void;
pub extern fn JPC_BoxShapeSettings_SetHalfExtent(in_settings: ?*JPC_BoxShapeSettings, in_half_extent: [*c]const f32) void;
pub extern fn JPC_BoxShapeSettings_GetConvexRadius(in_settings: ?*const JPC_BoxShapeSettings) f32;
pub extern fn JPC_BoxShapeSettings_SetConvexRadius(in_settings: ?*JPC_BoxShapeSettings, in_convex_radius: f32) void;
pub extern fn JPC_SphereShapeSettings_Create(in_radius: f32) ?*JPC_SphereShapeSettings;
pub extern fn JPC_SphereShapeSettings_GetRadius(in_settings: ?*const JPC_SphereShapeSettings) f32;
pub extern fn JPC_SphereShapeSettings_SetRadius(in_settings: ?*JPC_SphereShapeSettings, in_radius: f32) void;
pub extern fn JPC_TriangleShapeSettings_Create(in_v1: [*c]const f32, in_v2: [*c]const f32, in_v3: [*c]const f32) ?*JPC_TriangleShapeSettings;
pub extern fn JPC_TriangleShapeSettings_SetVertices(in_settings: ?*JPC_TriangleShapeSettings, in_v1: [*c]const f32, in_v2: [*c]const f32, in_v3: [*c]const f32) void;
pub extern fn JPC_TriangleShapeSettings_GetVertices(in_settings: ?*const JPC_TriangleShapeSettings, out_v1: [*c]f32, out_v2: [*c]f32, out_v3: [*c]f32) void;
pub extern fn JPC_TriangleShapeSettings_GetConvexRadius(in_settings: ?*const JPC_TriangleShapeSettings) f32;
pub extern fn JPC_TriangleShapeSettings_SetConvexRadius(in_settings: ?*JPC_TriangleShapeSettings, in_convex_radius: f32) void;
pub extern fn JPC_CapsuleShapeSettings_Create(in_half_height_of_cylinder: f32, in_radius: f32) ?*JPC_CapsuleShapeSettings;
pub extern fn JPC_CapsuleShapeSettings_GetHalfHeight(in_settings: ?*const JPC_CapsuleShapeSettings) f32;
pub extern fn JPC_CapsuleShapeSettings_SetHalfHeight(in_settings: ?*JPC_CapsuleShapeSettings, in_half_height_of_cylinder: f32) void;
pub extern fn JPC_CapsuleShapeSettings_GetRadius(in_settings: ?*const JPC_CapsuleShapeSettings) f32;
pub extern fn JPC_CapsuleShapeSettings_SetRadius(in_settings: ?*JPC_CapsuleShapeSettings, in_radius: f32) void;
pub extern fn JPC_TaperedCapsuleShapeSettings_Create(in_half_height: f32, in_top_radius: f32, in_bottom_radius: f32) ?*JPC_TaperedCapsuleShapeSettings;
pub extern fn JPC_TaperedCapsuleShapeSettings_GetHalfHeight(in_settings: ?*const JPC_TaperedCapsuleShapeSettings) f32;
pub extern fn JPC_TaperedCapsuleShapeSettings_SetHalfHeight(in_settings: ?*JPC_TaperedCapsuleShapeSettings, in_half_height: f32) void;
pub extern fn JPC_TaperedCapsuleShapeSettings_GetTopRadius(in_settings: ?*const JPC_TaperedCapsuleShapeSettings) f32;
pub extern fn JPC_TaperedCapsuleShapeSettings_SetTopRadius(in_settings: ?*JPC_TaperedCapsuleShapeSettings, in_top_radius: f32) void;
pub extern fn JPC_TaperedCapsuleShapeSettings_GetBottomRadius(in_settings: ?*const JPC_TaperedCapsuleShapeSettings) f32;
pub extern fn JPC_TaperedCapsuleShapeSettings_SetBottomRadius(in_settings: ?*JPC_TaperedCapsuleShapeSettings, in_bottom_radius: f32) void;
pub extern fn JPC_CylinderShapeSettings_Create(in_half_height: f32, in_radius: f32) ?*JPC_CylinderShapeSettings;
pub extern fn JPC_CylinderShapeSettings_GetConvexRadius(in_settings: ?*const JPC_CylinderShapeSettings) f32;
pub extern fn JPC_CylinderShapeSettings_SetConvexRadius(in_settings: ?*JPC_CylinderShapeSettings, in_convex_radius: f32) void;
pub extern fn JPC_CylinderShapeSettings_GetHalfHeight(in_settings: ?*const JPC_CylinderShapeSettings) f32;
pub extern fn JPC_CylinderShapeSettings_SetHalfHeight(in_settings: ?*JPC_CylinderShapeSettings, in_half_height: f32) void;
pub extern fn JPC_CylinderShapeSettings_GetRadius(in_settings: ?*const JPC_CylinderShapeSettings) f32;
pub extern fn JPC_CylinderShapeSettings_SetRadius(in_settings: ?*JPC_CylinderShapeSettings, in_radius: f32) void;
pub extern fn JPC_ConvexHullShapeSettings_Create(in_vertices: ?*const anyopaque, in_num_vertices: u32, in_vertex_size: u32) ?*JPC_ConvexHullShapeSettings;
pub extern fn JPC_ConvexHullShapeSettings_GetMaxConvexRadius(in_settings: ?*const JPC_ConvexHullShapeSettings) f32;
pub extern fn JPC_ConvexHullShapeSettings_SetMaxConvexRadius(in_settings: ?*JPC_ConvexHullShapeSettings, in_max_convex_radius: f32) void;
pub extern fn JPC_ConvexHullShapeSettings_GetMaxErrorConvexRadius(in_settings: ?*const JPC_ConvexHullShapeSettings) f32;
pub extern fn JPC_ConvexHullShapeSettings_SetMaxErrorConvexRadius(in_settings: ?*JPC_ConvexHullShapeSettings, in_max_err_convex_radius: f32) void;
pub extern fn JPC_ConvexHullShapeSettings_GetHullTolerance(in_settings: ?*const JPC_ConvexHullShapeSettings) f32;
pub extern fn JPC_ConvexHullShapeSettings_SetHullTolerance(in_settings: ?*JPC_ConvexHullShapeSettings, in_hull_tolerance: f32) void;
pub extern fn JPC_HeightFieldShapeSettings_Create(in_samples: [*c]const f32, in_height_field_size: u32) ?*JPC_HeightFieldShapeSettings;
pub extern fn JPC_HeightFieldShapeSettings_GetOffset(in_settings: ?*const JPC_HeightFieldShapeSettings, out_offset: [*c]f32) void;
pub extern fn JPC_HeightFieldShapeSettings_SetOffset(in_settings: ?*JPC_HeightFieldShapeSettings, in_offset: [*c]const f32) void;
pub extern fn JPC_HeightFieldShapeSettings_GetScale(in_settings: ?*const JPC_HeightFieldShapeSettings, out_scale: [*c]f32) void;
pub extern fn JPC_HeightFieldShapeSettings_SetScale(in_settings: ?*JPC_HeightFieldShapeSettings, in_scale: [*c]const f32) void;
pub extern fn JPC_HeightFieldShapeSettings_GetBlockSize(in_settings: ?*const JPC_HeightFieldShapeSettings) u32;
pub extern fn JPC_HeightFieldShapeSettings_SetBlockSize(in_settings: ?*JPC_HeightFieldShapeSettings, in_block_size: u32) void;
pub extern fn JPC_HeightFieldShapeSettings_GetBitsPerSample(in_settings: ?*const JPC_HeightFieldShapeSettings) u32;
pub extern fn JPC_HeightFieldShapeSettings_SetBitsPerSample(in_settings: ?*JPC_HeightFieldShapeSettings, in_num_bits: u32) void;
pub extern fn JPC_MeshShapeSettings_Create(in_vertices: ?*const anyopaque, in_num_vertices: u32, in_vertex_size: u32, in_indices: [*c]const u32, in_num_indices: u32) ?*JPC_MeshShapeSettings;
pub extern fn JPC_MeshShapeSettings_GetMaxTrianglesPerLeaf(in_settings: ?*const JPC_MeshShapeSettings) u32;
pub extern fn JPC_MeshShapeSettings_SetMaxTrianglesPerLeaf(in_settings: ?*JPC_MeshShapeSettings, in_max_triangles: u32) void;
pub extern fn JPC_MeshShapeSettings_Sanitize(in_settings: ?*JPC_MeshShapeSettings) void;
pub extern fn JPC_RotatedTranslatedShapeSettings_Create(in_inner_shape_settings: ?*const JPC_ShapeSettings, in_rotated: [*c]const f32, in_translated: [*c]const f32) ?*JPC_DecoratedShapeSettings;
pub extern fn JPC_ScaledShapeSettings_Create(in_inner_shape_settings: ?*const JPC_ShapeSettings, in_scale: [*c]const f32) ?*JPC_DecoratedShapeSettings;
pub extern fn JPC_OffsetCenterOfMassShapeSettings_Create(in_inner_shape_settings: ?*const JPC_ShapeSettings, in_center_of_mass: [*c]const f32) ?*JPC_DecoratedShapeSettings;
pub extern fn JPC_StaticCompoundShapeSettings_Create(...) ?*JPC_CompoundShapeSettings;
pub extern fn JPC_MutableCompoundShapeSettings_Create(...) ?*JPC_CompoundShapeSettings;
pub extern fn JPC_CompoundShapeSettings_AddShape(in_settings: ?*JPC_CompoundShapeSettings, in_position: [*c]const f32, in_rotation: [*c]const f32, in_shape: ?*const JPC_ShapeSettings, in_user_data: u32) void;
pub extern fn JPC_Shape_AddRef(in_shape: ?*JPC_Shape) void;
pub extern fn JPC_Shape_Release(in_shape: ?*JPC_Shape) void;
pub extern fn JPC_Shape_GetRefCount(in_shape: ?*const JPC_Shape) u32;
pub extern fn JPC_Shape_GetType(in_shape: ?*const JPC_Shape) JPC_ShapeType;
pub extern fn JPC_Shape_GetSubType(in_shape: ?*const JPC_Shape) JPC_ShapeSubType;
pub extern fn JPC_Shape_GetUserData(in_shape: ?*const JPC_Shape) u64;
pub extern fn JPC_Shape_SetUserData(in_shape: ?*JPC_Shape, in_user_data: u64) void;
pub extern fn JPC_Shape_GetVolume(in_shape: ?*const JPC_Shape) f32;
pub extern fn JPC_Shape_GetCenterOfMass(in_shape: ?*const JPC_Shape, out_position: [*c]f32) void;
pub extern fn JPC_Shape_GetLocalBounds(in_shape: ?*const JPC_Shape) JPC_AABox;
pub extern fn JPC_Shape_GetSurfaceNormal(in_shape: ?*const JPC_Shape, in_sub_shape_id: JPC_SubShapeID, in_point: [*c]const f32, out_normal: [*c]f32) void;
pub extern fn JPC_Shape_GetSupportingFace(in_shape: ?*const JPC_Shape, in_sub_shape_id: JPC_SubShapeID, in_direction: [*c]const f32, in_scale: [*c]const f32, in_transform: [*c]const f32) JPC_Shape_SupportingFace;
pub extern fn JPC_Shape_CastRay(in_shape: ?*const JPC_Shape, in_ray: [*c]const JPC_RayCast, in_id_creator: [*c]const JPC_SubShapeIDCreator, io_hit: [*c]JPC_RayCastResult) bool;
pub extern fn JPC_Shape_SaveBinaryState(in_shape: ?*const JPC_Shape, in_stream_out: ?*anyopaque) void;
pub extern fn JPC_Shape_SaveWithChildren(in_shape: ?*const JPC_Shape, in_stream_out: ?*anyopaque, io_shape_map: ?*JPC_ShapeToIDMap, io_material_map: ?*JPC_MaterialToIDMap) void;
pub extern fn JPC_Shape_SaveWithChildren_All(in_shape: ?*const JPC_Shape, in_stream_out: ?*anyopaque) void;
pub extern fn JPC_Shape_sRestoreFromBinaryState(in_stream_in: ?*anyopaque) ?*JPC_Shape;
pub extern fn JPC_Shape_sRestoreWithChildren(in_stream_in: ?*anyopaque, io_shape_map: ?*JPC_IDToShapeMap, io_material_map: ?*JPC_IDToMaterialMap) ?*JPC_Shape;
pub extern fn JPC_Shape_sRestoreWithChildren_All(in_stream_in: ?*anyopaque) ?*JPC_Shape;
pub extern fn JPC_ShapeToIDMap_Create(...) ?*JPC_ShapeToIDMap;
pub extern fn JPC_ShapeToIDMap_Add(in_map: ?*JPC_ShapeToIDMap, in_shapes: [*c]const ?*const JPC_Shape, in_num_shapes: u32) void;
pub extern fn JPC_ShapeToIDMap_Destroy(in_map: ?*JPC_ShapeToIDMap) void;
pub extern fn JPC_MaterialToIDMap_Create(...) ?*JPC_MaterialToIDMap;
pub extern fn JPC_MaterialToIDMap_Add(in_map: ?*JPC_MaterialToIDMap, in_materials: [*c]const ?*const JPC_PhysicsMaterial, in_num_materials: u32) void;
pub extern fn JPC_MaterialToIDMap_Destroy(in_map: ?*JPC_MaterialToIDMap) void;
pub extern fn JPC_IDToShapeMap_Create(...) ?*JPC_IDToShapeMap;
pub extern fn JPC_IDToShapeMap_Add(in_map: ?*JPC_IDToShapeMap, in_shapes: [*c]const ?*JPC_Shape, in_num_shapes: u32) void;
pub extern fn JPC_IDToShapeMap_Destroy(in_map: ?*JPC_ShapeToIDMap) void;
pub extern fn JPC_IDToMaterialMap_Create(...) ?*JPC_IDToMaterialMap;
pub extern fn JPC_IDToMaterialMap_Add(in_map: ?*JPC_IDToMaterialMap, in_materials: [*c]const ?*JPC_PhysicsMaterial, in_num_materials: u32) void;
pub extern fn JPC_IDToMaterialMap_Destroy(in_map: ?*JPC_IDToMaterialMap) void;
pub extern fn JPC_BoxShape_GetHalfExtent(in_shape: ?*const JPC_BoxShape, out_half_extent: [*c]f32) void;
pub extern fn JPC_ConvexHullShape_GetNumPoints(in_shape: ?*const JPC_ConvexHullShape) u32;
pub extern fn JPC_ConvexHullShape_GetPoint(in_shape: ?*const JPC_ConvexHullShape, in_point_index: u32, out_point: [*c]f32) void;
pub extern fn JPC_ConvexHullShape_GetNumFaces(in_shape: ?*const JPC_ConvexHullShape) u32;
pub extern fn JPC_ConvexHullShape_GetNumVerticesInFace(in_shape: ?*const JPC_ConvexHullShape, in_face_index: u32) u32;
pub extern fn JPC_ConvexHullShape_GetFaceVertices(in_shape: ?*const JPC_ConvexHullShape, in_face_index: u32, in_max_vertices: u32, out_vertices: [*c]u32) u32;
pub extern fn JPC_DecoratedShape_GetInnerShape(in_shape: ?*const JPC_DecoratedShape) ?*const JPC_Shape;
pub extern fn JPC_RotatedTranslatedShape_GetRotation(in_shape: ?*const JPC_RotatedTranslatedShape, out_rotation: [*c]f32) void;
pub extern fn JPC_RotatedTranslatedShape_GetPosition(in_shape: ?*const JPC_RotatedTranslatedShape, out_position: [*c]f32) void;
pub extern fn JPC_ConstraintSettings_AddRef(in_settings: ?*JPC_ConstraintSettings) void;
pub extern fn JPC_ConstraintSettings_Release(in_settings: ?*JPC_ConstraintSettings) void;
pub extern fn JPC_ConstraintSettings_GetRefCount(in_settings: ?*const JPC_ConstraintSettings) u32;
pub extern fn JPC_ConstraintSettings_GetUserData(in_settings: ?*const JPC_ConstraintSettings) u64;
pub extern fn JPC_ConstraintSettings_SetUserData(in_settings: ?*JPC_ConstraintSettings, in_user_data: u64) void;
pub extern fn JPC_TwoBodyConstraintSettings_CreateConstraint(in_settings: ?*const JPC_TwoBodyConstraintSettings, in_body1: [*c]JPC_Body, in_body2: [*c]JPC_Body) ?*JPC_Constraint;
pub extern fn JPC_FixedConstraintSettings_Create(...) ?*JPC_FixedConstraintSettings;
pub extern fn JPC_FixedConstraintSettings_SetSpace(in_settings: ?*JPC_FixedConstraintSettings, in_space: JPC_ConstraintSpace) void;
pub extern fn JPC_FixedConstraintSettings_SetAutoDetectPoint(in_settings: ?*JPC_FixedConstraintSettings, in_enabled: bool) void;
pub extern fn JPC_Constraint_AddRef(in_shape: ?*JPC_Constraint) void;
pub extern fn JPC_Constraint_Release(in_shape: ?*JPC_Constraint) void;
pub extern fn JPC_Constraint_GetRefCount(in_shape: ?*const JPC_Constraint) u32;
pub extern fn JPC_Constraint_GetType(in_shape: ?*const JPC_Constraint) JPC_ConstraintType;
pub extern fn JPC_Constraint_GetSubType(in_shape: ?*const JPC_Constraint) JPC_ConstraintSubType;
pub extern fn JPC_Constraint_GetUserData(in_shape: ?*const JPC_Constraint) u64;
pub extern fn JPC_Constraint_SetUserData(in_shape: ?*JPC_Constraint, in_user_data: u64) void;
pub extern fn JPC_BodyInterface_CreateBody(in_iface: ?*JPC_BodyInterface, in_setting: [*c]const JPC_BodyCreationSettings) [*c]JPC_Body;
pub extern fn JPC_BodyInterface_CreateBodyWithID(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_settings: [*c]const JPC_BodyCreationSettings) [*c]JPC_Body;
pub extern fn JPC_BodyInterface_DestroyBody(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID) void;
pub extern fn JPC_BodyInterface_DestroyBodies(in_iface: ?*JPC_BodyInterface, in_body_ids: [*c]const JPC_BodyID, in_num_bodies: c_int) void;
pub extern fn JPC_BodyInterface_AddBodiesAbort(in_iface: ?*JPC_BodyInterface, in_body_ids: [*c]JPC_BodyID, in_num_bodies: c_int, add_state: ?*JPC_BodyInterface_AddState) void;
pub extern fn JPC_BodyInterface_AddBodiesFinalize(in_iface: ?*JPC_BodyInterface, in_body_ids: [*c]JPC_BodyID, in_num_bodies: c_int, add_state: ?*JPC_BodyInterface_AddState, in_mode: JPC_Activation) void;
pub extern fn JPC_BodyInterface_AddBodiesPrepare(in_iface: ?*JPC_BodyInterface, in_body_ids: [*c]JPC_BodyID, in_num_bodies: c_int) ?*JPC_BodyInterface_AddState;
pub extern fn JPC_BodyInterface_AddBody(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_mode: JPC_Activation) void;
pub extern fn JPC_BodyInterface_RemoveBody(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID) void;
pub extern fn JPC_BodyInterface_RemoveBodies(in_iface: ?*JPC_BodyInterface, in_body_ids: [*c]JPC_BodyID, in_num_bodies: c_int) void;
pub extern fn JPC_BodyInterface_CreateAndAddBody(in_iface: ?*JPC_BodyInterface, in_settings: [*c]const JPC_BodyCreationSettings, in_mode: JPC_Activation) JPC_BodyID;
pub extern fn JPC_BodyInterface_IsAdded(in_iface: ?*const JPC_BodyInterface, in_body_id: JPC_BodyID) bool;
pub extern fn JPC_BodyInterface_SetLinearAndAngularVelocity(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_linear_velocity: [*c]const f32, in_angular_velocity: [*c]const f32) void;
pub extern fn JPC_BodyInterface_GetLinearAndAngularVelocity(in_iface: ?*const JPC_BodyInterface, in_body_id: JPC_BodyID, out_linear_velocity: [*c]f32, out_angular_velocity: [*c]f32) void;
pub extern fn JPC_BodyInterface_SetLinearVelocity(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_velocity: [*c]const f32) void;
pub extern fn JPC_BodyInterface_GetLinearVelocity(in_iface: ?*const JPC_BodyInterface, in_body_id: JPC_BodyID, out_velocity: [*c]f32) void;
pub extern fn JPC_BodyInterface_AddLinearVelocity(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_velocity: [*c]const f32) void;
pub extern fn JPC_BodyInterface_AddLinearAndAngularVelocity(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_linear_velocity: [*c]const f32, in_angular_velocity: [*c]const f32) void;
pub extern fn JPC_BodyInterface_SetAngularVelocity(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_velocity: [*c]const f32) void;
pub extern fn JPC_BodyInterface_GetAngularVelocity(in_iface: ?*const JPC_BodyInterface, in_body_id: JPC_BodyID, out_velocity: [*c]f32) void;
pub extern fn JPC_BodyInterface_GetPointVelocity(in_iface: ?*const JPC_BodyInterface, in_body_id: JPC_BodyID, in_point: [*c]const JPC_Real, out_velocity: [*c]f32) void;
pub extern fn JPC_BodyInterface_GetPosition(in_iface: ?*const JPC_BodyInterface, in_body_id: JPC_BodyID, out_position: [*c]JPC_Real) void;
pub extern fn JPC_BodyInterface_SetPosition(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_position: [*c]const JPC_Real, in_activation: JPC_Activation) void;
pub extern fn JPC_BodyInterface_GetCenterOfMassPosition(in_iface: ?*const JPC_BodyInterface, in_body_id: JPC_BodyID, out_position: [*c]JPC_Real) void;
pub extern fn JPC_BodyInterface_GetRotation(in_iface: ?*const JPC_BodyInterface, in_body_id: JPC_BodyID, out_rotation: [*c]f32) void;
pub extern fn JPC_BodyInterface_SetRotation(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_rotation: [*c]const f32, in_activation: JPC_Activation) void;
pub extern fn JPC_BodyInterface_ActivateBody(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID) void;
pub extern fn JPC_BodyInterface_ActivateBodies(in_iface: ?*JPC_BodyInterface, in_body_ids: [*c]const JPC_BodyID, in_num_bodies: c_int) void;
pub extern fn JPC_BodyInterface_DeactivateBody(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID) void;
pub extern fn JPC_BodyInterface_DeactivateBodies(in_iface: ?*JPC_BodyInterface, in_body_ids: [*c]const JPC_BodyID, in_num_bodies: c_int) void;
pub extern fn JPC_BodyInterface_IsActive(in_iface: ?*const JPC_BodyInterface, in_body_id: JPC_BodyID) bool;
pub extern fn JPC_BodyInterface_SetShape(in_iface: ?*const JPC_BodyInterface, in_body_id: JPC_BodyID, in_shape: ?*const JPC_Shape, in_update_mass_properties: bool, in_activation_mode: JPC_Activation) void;
pub extern fn JPC_BodyInterface_SetPositionRotationAndVelocity(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_position: [*c]const JPC_Real, in_rotation: [*c]const f32, in_linear_velocity: [*c]const f32, in_angular_velocity: [*c]const f32) void;
pub extern fn JPC_BodyInterface_AddForce(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_force: [*c]const f32) void;
pub extern fn JPC_BodyInterface_AddForceAtPosition(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_force: [*c]const f32, in_position: [*c]const JPC_Real) void;
pub extern fn JPC_BodyInterface_AddTorque(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_torque: [*c]const f32) void;
pub extern fn JPC_BodyInterface_AddForceAndTorque(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_force: [*c]const f32, in_torque: [*c]const f32) void;
pub extern fn JPC_BodyInterface_AddImpulse(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_impulse: [*c]const f32) void;
pub extern fn JPC_BodyInterface_AddImpulseAtPosition(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_impulse: [*c]const f32, in_position: [*c]const JPC_Real) void;
pub extern fn JPC_BodyInterface_AddAngularImpulse(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_impulse: [*c]const f32) void;
pub extern fn JPC_BodyInterface_GetMotionType(in_iface: ?*const JPC_BodyInterface, in_body_id: JPC_BodyID) JPC_MotionType;
pub extern fn JPC_BodyInterface_SetMotionType(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, motion_type: JPC_MotionType, activation: JPC_Activation) void;
pub extern fn JPC_BodyInterface_GetObjectLayer(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID) JPC_ObjectLayer;
pub extern fn JPC_BodyInterface_SetObjectLayer(in_iface: ?*JPC_BodyInterface, in_body_id: JPC_BodyID, in_layer: JPC_ObjectLayer) void;
pub extern fn JPC_Body_GetID(in_body: [*c]const JPC_Body) JPC_BodyID;
pub extern fn JPC_Body_IsActive(in_body: [*c]const JPC_Body) bool;
pub extern fn JPC_Body_IsStatic(in_body: [*c]const JPC_Body) bool;
pub extern fn JPC_Body_IsKinematic(in_body: [*c]const JPC_Body) bool;
pub extern fn JPC_Body_IsDynamic(in_body: [*c]const JPC_Body) bool;
pub extern fn JPC_Body_CanBeKinematicOrDynamic(in_body: [*c]const JPC_Body) bool;
pub extern fn JPC_Body_SetIsSensor(in_body: [*c]JPC_Body, in_is_sensor: bool) void;
pub extern fn JPC_Body_IsSensor(in_body: [*c]const JPC_Body) bool;
pub extern fn JPC_Body_GetMotionType(in_body: [*c]const JPC_Body) JPC_MotionType;
pub extern fn JPC_Body_SetMotionType(in_body: [*c]JPC_Body, in_motion_type: JPC_MotionType) void;
pub extern fn JPC_Body_GetBroadPhaseLayer(in_body: [*c]const JPC_Body) JPC_BroadPhaseLayer;
pub extern fn JPC_Body_GetObjectLayer(in_body: [*c]const JPC_Body) JPC_ObjectLayer;
pub extern fn JPC_Body_GetCollisionGroup(in_body: [*c]JPC_Body) [*c]JPC_CollisionGroup;
pub extern fn JPC_Body_SetCollisionGroup(in_body: [*c]JPC_Body, in_group: [*c]const JPC_CollisionGroup) void;
pub extern fn JPC_Body_GetAllowSleeping(in_body: [*c]const JPC_Body) bool;
pub extern fn JPC_Body_SetAllowSleeping(in_body: [*c]JPC_Body, in_allow_sleeping: bool) void;
pub extern fn JPC_Body_GetFriction(in_body: [*c]const JPC_Body) f32;
pub extern fn JPC_Body_SetFriction(in_body: [*c]JPC_Body, in_friction: f32) void;
pub extern fn JPC_Body_GetRestitution(in_body: [*c]const JPC_Body) f32;
pub extern fn JPC_Body_SetRestitution(in_body: [*c]JPC_Body, in_restitution: f32) void;
pub extern fn JPC_Body_GetLinearVelocity(in_body: [*c]const JPC_Body, out_linear_velocity: [*c]f32) void;
pub extern fn JPC_Body_SetLinearVelocity(in_body: [*c]JPC_Body, in_linear_velocity: [*c]const f32) void;
pub extern fn JPC_Body_SetLinearVelocityClamped(in_body: [*c]JPC_Body, in_linear_velocity: [*c]const f32) void;
pub extern fn JPC_Body_GetAngularVelocity(in_body: [*c]const JPC_Body, out_angular_velocity: [*c]f32) void;
pub extern fn JPC_Body_SetAngularVelocity(in_body: [*c]JPC_Body, in_angular_velocity: [*c]const f32) void;
pub extern fn JPC_Body_SetAngularVelocityClamped(in_body: [*c]JPC_Body, in_angular_velocity: [*c]const f32) void;
pub extern fn JPC_Body_GetPointVelocityCOM(in_body: [*c]const JPC_Body, in_point_relative_to_com: [*c]const f32, out_velocity: [*c]f32) void;
pub extern fn JPC_Body_GetPointVelocity(in_body: [*c]const JPC_Body, in_point: [*c]const JPC_Real, out_velocity: [*c]f32) void;
pub extern fn JPC_Body_AddForce(in_body: [*c]JPC_Body, in_force: [*c]const f32) void;
pub extern fn JPC_Body_AddForceAtPosition(in_body: [*c]JPC_Body, in_force: [*c]const f32, in_position: [*c]const JPC_Real) void;
pub extern fn JPC_Body_AddTorque(in_body: [*c]JPC_Body, in_torque: [*c]const f32) void;
pub extern fn JPC_Body_GetInverseInertia(in_body: [*c]const JPC_Body, out_inverse_inertia: [*c]f32) void;
pub extern fn JPC_Body_AddImpulse(in_body: [*c]JPC_Body, in_impulse: [*c]const f32) void;
pub extern fn JPC_Body_AddImpulseAtPosition(in_body: [*c]JPC_Body, in_impulse: [*c]const f32, in_position: [*c]const JPC_Real) void;
pub extern fn JPC_Body_AddAngularImpulse(in_body: [*c]JPC_Body, in_angular_impulse: [*c]const f32) void;
pub extern fn JPC_Body_MoveKinematic(in_body: [*c]JPC_Body, in_target_position: [*c]const JPC_Real, in_target_rotation: [*c]const f32, in_delta_time: f32) void;
pub extern fn JPC_Body_ApplyBuoyancyImpulse(in_body: [*c]JPC_Body, in_surface_position: [*c]const JPC_Real, in_surface_normal: [*c]const f32, in_buoyancy: f32, in_linear_drag: f32, in_angular_drag: f32, in_fluid_velocity: [*c]const f32, in_gravity: [*c]const f32, in_delta_time: f32) void;
pub extern fn JPC_Body_IsInBroadPhase(in_body: [*c]const JPC_Body) bool;
pub extern fn JPC_Body_IsCollisionCacheInvalid(in_body: [*c]const JPC_Body) bool;
pub extern fn JPC_Body_GetShape(in_body: [*c]const JPC_Body) ?*const JPC_Shape;
pub extern fn JPC_Body_GetPosition(in_body: [*c]const JPC_Body, out_position: [*c]JPC_Real) void;
pub extern fn JPC_Body_GetRotation(in_body: [*c]const JPC_Body, out_rotation: [*c]f32) void;
pub extern fn JPC_Body_GetWorldTransform(in_body: [*c]const JPC_Body, out_rotation: [*c]f32, out_translation: [*c]JPC_Real) void;
pub extern fn JPC_Body_GetCenterOfMassPosition(in_body: [*c]const JPC_Body, out_position: [*c]JPC_Real) void;
pub extern fn JPC_Body_GetCenterOfMassTransform(in_body: [*c]const JPC_Body, out_rotation: [*c]f32, out_translation: [*c]JPC_Real) void;
pub extern fn JPC_Body_GetInverseCenterOfMassTransform(in_body: [*c]const JPC_Body, out_rotation: [*c]f32, out_translation: [*c]JPC_Real) void;
pub extern fn JPC_Body_GetWorldSpaceBounds(in_body: [*c]const JPC_Body, out_min: [*c]f32, out_max: [*c]f32) void;
pub extern fn JPC_Body_GetMotionProperties(in_body: [*c]JPC_Body) [*c]JPC_MotionProperties;
pub extern fn JPC_Body_GetUserData(in_body: [*c]const JPC_Body) u64;
pub extern fn JPC_Body_SetUserData(in_body: [*c]JPC_Body, in_user_data: u64) void;
pub extern fn JPC_Body_GetWorldSpaceSurfaceNormal(in_body: [*c]const JPC_Body, in_sub_shape_id: JPC_SubShapeID, in_position: [*c]const JPC_Real, out_normal_vector: [*c]f32) void;
pub extern fn JPC_Body_GetFixedToWorld(...) [*c]JPC_Body;
pub extern fn JPC_BodyID_GetIndex(in_body_id: JPC_BodyID) u32;
pub extern fn JPC_BodyID_GetSequenceNumber(in_body_id: JPC_BodyID) u8;
pub extern fn JPC_BodyID_IsInvalid(in_body_id: JPC_BodyID) bool;
pub extern fn JPC_CharacterSettings_Create(...) [*c]JPC_CharacterSettings;
pub extern fn JPC_CharacterSettings_Release(in_settings: [*c]JPC_CharacterSettings) void;
pub extern fn JPC_CharacterSettings_AddRef(in_settings: [*c]JPC_CharacterSettings) void;
pub extern fn JPC_Character_Create(in_settings: [*c]const JPC_CharacterSettings, in_position: [*c]const JPC_Real, in_rotation: [*c]const f32, in_user_data: u64, in_physics_system: ?*JPC_PhysicsSystem) ?*JPC_Character;
pub extern fn JPC_Character_Destroy(in_character: ?*JPC_Character) void;
pub extern fn JPC_Character_AddToPhysicsSystem(in_character: ?*JPC_Character, in_activation: JPC_Activation, in_lock_bodies: bool) void;
pub extern fn JPC_Character_RemoveFromPhysicsSystem(in_character: ?*JPC_Character, in_lock_bodies: bool) void;
pub extern fn JPC_Character_GetPosition(in_character: ?*const JPC_Character, out_position: [*c]JPC_Real) void;
pub extern fn JPC_Character_SetPosition(in_character: ?*JPC_Character, in_position: [*c]const JPC_Real) void;
pub extern fn JPC_Character_GetLinearVelocity(in_character: ?*const JPC_Character, out_linear_velocity: [*c]f32) void;
pub extern fn JPC_Character_SetLinearVelocity(in_character: ?*JPC_Character, in_linear_velocity: [*c]const f32) void;
pub extern fn JPC_CharacterVirtualSettings_Create(...) [*c]JPC_CharacterVirtualSettings;
pub extern fn JPC_CharacterVirtualSettings_Release(in_settings: [*c]JPC_CharacterVirtualSettings) void;
pub extern fn JPC_CharacterVirtual_Create(in_settings: [*c]const JPC_CharacterVirtualSettings, in_position: [*c]const JPC_Real, in_rotation: [*c]const f32, in_physics_system: ?*JPC_PhysicsSystem) ?*JPC_CharacterVirtual;
pub extern fn JPC_CharacterVirtual_Destroy(in_character: ?*JPC_CharacterVirtual) void;
pub extern fn JPC_CharacterVirtual_Update(in_character: ?*JPC_CharacterVirtual, in_delta_time: f32, in_gravity: [*c]const f32, in_broad_phase_layer_filter: ?*const anyopaque, in_object_layer_filter: ?*const anyopaque, in_body_filter: ?*const anyopaque, in_shape_filter: ?*const anyopaque, in_temp_allocator: ?*JPC_TempAllocator) void;
pub extern fn JPC_CharacterVirtual_ExtendedUpdate(in_character: ?*JPC_CharacterVirtual, in_delta_time: f32, in_gravity: [*c]const f32, in_settings: ?*const anyopaque, in_broad_phase_layer_filter: ?*const anyopaque, in_object_layer_filter: ?*const anyopaque, in_body_filter: ?*const anyopaque, in_shape_filter: ?*const anyopaque, in_temp_allocator: ?*JPC_TempAllocator) void;
pub extern fn JPC_CharacterVirtual_SetListener(in_character: ?*JPC_CharacterVirtual, in_listener: ?*anyopaque) void;
pub extern fn JPC_CharacterVirtual_UpdateGroundVelocity(in_character: ?*JPC_CharacterVirtual) void;
pub extern fn JPC_CharacterVirtual_GetGroundVelocity(in_character: ?*const JPC_CharacterVirtual, out_ground_velocity: [*c]f32) void;
pub extern fn JPC_CharacterVirtual_GetGroundState(in_character: ?*JPC_CharacterVirtual) JPC_CharacterGroundState;
pub extern fn JPC_CharacterVirtual_GetPosition(in_character: ?*const JPC_CharacterVirtual, out_position: [*c]JPC_Real) void;
pub extern fn JPC_CharacterVirtual_SetPosition(in_character: ?*JPC_CharacterVirtual, in_position: [*c]const JPC_Real) void;
pub extern fn JPC_CharacterVirtual_GetRotation(in_character: ?*const JPC_CharacterVirtual, out_rotation: [*c]f32) void;
pub extern fn JPC_CharacterVirtual_SetRotation(in_character: ?*JPC_CharacterVirtual, in_rotation: [*c]const f32) void;
pub extern fn JPC_CharacterVirtual_GetLinearVelocity(in_character: ?*const JPC_CharacterVirtual, out_linear_velocity: [*c]f32) void;
pub extern fn JPC_CharacterVirtual_SetLinearVelocity(in_character: ?*JPC_CharacterVirtual, in_linear_velocity: [*c]const f32) void;

pub const __VERSION__ = "Aro aro-zig";
pub const __Aro__ = "";
pub const __STDC__ = @as(c_int, 1);
pub const __STDC_HOSTED__ = @as(c_int, 1);
pub const __STDC_UTF_16__ = @as(c_int, 1);
pub const __STDC_UTF_32__ = @as(c_int, 1);
pub const __STDC_EMBED_NOT_FOUND__ = @as(c_int, 0);
pub const __STDC_EMBED_FOUND__ = @as(c_int, 1);
pub const __STDC_EMBED_EMPTY__ = @as(c_int, 2);
pub const __STDC_VERSION__ = @as(c_long, 201710);
pub const __GNUC__ = @as(c_int, 7);
pub const __GNUC_MINOR__ = @as(c_int, 1);
pub const __GNUC_PATCHLEVEL__ = @as(c_int, 0);
pub const __ARO_EMULATE_CLANG__ = @as(c_int, 1);
pub const __ARO_EMULATE_GCC__ = @as(c_int, 2);
pub const __ARO_EMULATE_MSVC__ = @as(c_int, 3);
pub const __ARO_EMULATE__ = __ARO_EMULATE_GCC__;
pub inline fn __building_module(x: anytype) @TypeOf(@as(c_int, 0)) {
    _ = &x;
    return @as(c_int, 0);
}
pub const linux = @as(c_int, 1);
pub const __linux = @as(c_int, 1);
pub const __linux__ = @as(c_int, 1);
pub const unix = @as(c_int, 1);
pub const __unix = @as(c_int, 1);
pub const __unix__ = @as(c_int, 1);
pub const __code_model_small__ = @as(c_int, 1);
pub const __amd64__ = @as(c_int, 1);
pub const __amd64 = @as(c_int, 1);
pub const __x86_64__ = @as(c_int, 1);
pub const __x86_64 = @as(c_int, 1);
pub const __SEG_GS = @as(c_int, 1);
pub const __SEG_FS = @as(c_int, 1);
pub const __seg_gs = @compileError("unable to translate macro: undefined identifier `address_space`"); // <builtin>:32:9
pub const __seg_fs = @compileError("unable to translate macro: undefined identifier `address_space`"); // <builtin>:33:9
pub const __FXSR__ = @as(c_int, 1);
pub const __SSE2__ = @as(c_int, 1);
pub const __SSE__ = @as(c_int, 1);
pub const __SSE_MATH__ = @as(c_int, 1);
pub const __MMX__ = @as(c_int, 1);
pub const __GCC_HAVE_SYNC_COMPARE_AND_SWAP_8 = @as(c_int, 1);
pub const __SIZEOF_FLOAT128__ = @as(c_int, 16);
pub const _LP64 = @as(c_int, 1);
pub const __LP64__ = @as(c_int, 1);
pub const __FLOAT128__ = @as(c_int, 1);
pub const __ORDER_LITTLE_ENDIAN__ = @as(c_int, 1234);
pub const __ORDER_BIG_ENDIAN__ = @as(c_int, 4321);
pub const __ORDER_PDP_ENDIAN__ = @as(c_int, 3412);
pub const __BYTE_ORDER__ = __ORDER_LITTLE_ENDIAN__;
pub const __LITTLE_ENDIAN__ = @as(c_int, 1);
pub const __ELF__ = @as(c_int, 1);
pub const __ATOMIC_RELAXED = @as(c_int, 0);
pub const __ATOMIC_CONSUME = @as(c_int, 1);
pub const __ATOMIC_ACQUIRE = @as(c_int, 2);
pub const __ATOMIC_RELEASE = @as(c_int, 3);
pub const __ATOMIC_ACQ_REL = @as(c_int, 4);
pub const __ATOMIC_SEQ_CST = @as(c_int, 5);
pub const __ATOMIC_BOOL_LOCK_FREE = @as(c_int, 1);
pub const __ATOMIC_CHAR_LOCK_FREE = @as(c_int, 1);
pub const __ATOMIC_CHAR16_T_LOCK_FREE = @as(c_int, 1);
pub const __ATOMIC_CHAR32_T_LOCK_FREE = @as(c_int, 1);
pub const __ATOMIC_WCHAR_T_LOCK_FREE = @as(c_int, 1);
pub const __ATOMIC_SHORT_LOCK_FREE = @as(c_int, 1);
pub const __ATOMIC_INT_LOCK_FREE = @as(c_int, 1);
pub const __ATOMIC_LONG_LOCK_FREE = @as(c_int, 1);
pub const __ATOMIC_LLONG_LOCK_FREE = @as(c_int, 1);
pub const __ATOMIC_POINTER_LOCK_FREE = @as(c_int, 1);
pub const __CHAR_BIT__ = @as(c_int, 8);
pub const __BOOL_WIDTH__ = @as(c_int, 8);
pub const __SCHAR_MAX__ = @as(c_int, 127);
pub const __SCHAR_WIDTH__ = @as(c_int, 8);
pub const __SHRT_MAX__ = @as(c_int, 32767);
pub const __SHRT_WIDTH__ = @as(c_int, 16);
pub const __INT_MAX__ = __helpers.promoteIntLiteral(c_int, 2147483647, .decimal);
pub const __INT_WIDTH__ = @as(c_int, 32);
pub const __LONG_MAX__ = __helpers.promoteIntLiteral(c_long, 9223372036854775807, .decimal);
pub const __LONG_WIDTH__ = @as(c_int, 64);
pub const __LONG_LONG_MAX__ = @as(c_longlong, 9223372036854775807);
pub const __LONG_LONG_WIDTH__ = @as(c_int, 64);
pub const __WCHAR_MAX__ = __helpers.promoteIntLiteral(c_int, 2147483647, .decimal);
pub const __WCHAR_WIDTH__ = @as(c_int, 32);
pub const __INTMAX_MAX__ = __helpers.promoteIntLiteral(c_long, 9223372036854775807, .decimal);
pub const __INTMAX_WIDTH__ = @as(c_int, 64);
pub const __SIZE_MAX__ = __helpers.promoteIntLiteral(c_ulong, 18446744073709551615, .decimal);
pub const __SIZE_WIDTH__ = @as(c_int, 64);
pub const __UINTMAX_MAX__ = __helpers.promoteIntLiteral(c_ulong, 18446744073709551615, .decimal);
pub const __UINTMAX_WIDTH__ = @as(c_int, 64);
pub const __PTRDIFF_MAX__ = __helpers.promoteIntLiteral(c_long, 9223372036854775807, .decimal);
pub const __PTRDIFF_WIDTH__ = @as(c_int, 64);
pub const __INTPTR_MAX__ = __helpers.promoteIntLiteral(c_long, 9223372036854775807, .decimal);
pub const __INTPTR_WIDTH__ = @as(c_int, 64);
pub const __UINTPTR_MAX__ = __helpers.promoteIntLiteral(c_ulong, 18446744073709551615, .decimal);
pub const __UINTPTR_WIDTH__ = @as(c_int, 64);
pub const __SIG_ATOMIC_MAX__ = __helpers.promoteIntLiteral(c_int, 2147483647, .decimal);
pub const __SIG_ATOMIC_WIDTH__ = @as(c_int, 32);
pub const __BITINT_MAXWIDTH__ = __helpers.promoteIntLiteral(c_int, 65535, .decimal);
pub const __SIZEOF_FLOAT__ = @as(c_int, 4);
pub const __SIZEOF_DOUBLE__ = @as(c_int, 8);
pub const __SIZEOF_LONG_DOUBLE__ = @as(c_int, 10);
pub const __SIZEOF_SHORT__ = @as(c_int, 2);
pub const __SIZEOF_INT__ = @as(c_int, 4);
pub const __SIZEOF_LONG__ = @as(c_int, 8);
pub const __SIZEOF_LONG_LONG__ = @as(c_int, 8);
pub const __SIZEOF_POINTER__ = @as(c_int, 8);
pub const __SIZEOF_PTRDIFF_T__ = @as(c_int, 8);
pub const __SIZEOF_SIZE_T__ = @as(c_int, 8);
pub const __SIZEOF_WCHAR_T__ = @as(c_int, 4);
pub const __SIZEOF_INT128__ = @as(c_int, 16);
pub const __INTPTR_TYPE__ = c_long;
pub const __UINTPTR_TYPE__ = c_ulong;
pub const __INTMAX_TYPE__ = c_long;
pub const __INTMAX_C_SUFFIX__ = @compileError("unable to translate macro: undefined identifier `L`"); // <builtin>:110:9
pub const __UINTMAX_TYPE__ = c_ulong;
pub const __UINTMAX_C_SUFFIX__ = @compileError("unable to translate macro: undefined identifier `UL`"); // <builtin>:112:9
pub const __PTRDIFF_TYPE__ = c_long;
pub const __SIZE_TYPE__ = c_ulong;
pub const __WCHAR_TYPE__ = c_int;
pub const __CHAR16_TYPE__ = c_ushort;
pub const __CHAR32_TYPE__ = c_uint;
pub const __INT8_TYPE__ = i8;
pub const __INT8_FMTd__ = "hhd";
pub const __INT8_FMTi__ = "hhi";
pub const __INT8_C_SUFFIX__ = "";
pub const __INT16_TYPE__ = c_short;
pub const __INT16_FMTd__ = "hd";
pub const __INT16_FMTi__ = "hi";
pub const __INT16_C_SUFFIX__ = "";
pub const __INT32_TYPE__ = c_int;
pub const __INT32_FMTd__ = "d";
pub const __INT32_FMTi__ = "i";
pub const __INT32_C_SUFFIX__ = "";
pub const __INT64_TYPE__ = c_long;
pub const __INT64_FMTd__ = "ld";
pub const __INT64_FMTi__ = "li";
pub const __INT64_C_SUFFIX__ = @compileError("unable to translate macro: undefined identifier `L`"); // <builtin>:133:9
pub const __UINT8_TYPE__ = u8;
pub const __UINT8_FMTo__ = "hho";
pub const __UINT8_FMTu__ = "hhu";
pub const __UINT8_FMTx__ = "hhx";
pub const __UINT8_FMTX__ = "hhX";
pub const __UINT8_C_SUFFIX__ = "";
pub const __UINT8_MAX__ = @as(c_int, 255);
pub const __INT8_MAX__ = @as(c_int, 127);
pub const __UINT16_TYPE__ = c_ushort;
pub const __UINT16_FMTo__ = "ho";
pub const __UINT16_FMTu__ = "hu";
pub const __UINT16_FMTx__ = "hx";
pub const __UINT16_FMTX__ = "hX";
pub const __UINT16_C_SUFFIX__ = "";
pub const __UINT16_MAX__ = __helpers.promoteIntLiteral(c_int, 65535, .decimal);
pub const __INT16_MAX__ = @as(c_int, 32767);
pub const __UINT32_TYPE__ = c_uint;
pub const __UINT32_FMTo__ = "o";
pub const __UINT32_FMTu__ = "u";
pub const __UINT32_FMTx__ = "x";
pub const __UINT32_FMTX__ = "X";
pub const __UINT32_C_SUFFIX__ = @compileError("unable to translate macro: undefined identifier `U`"); // <builtin>:155:9
pub const __UINT32_MAX__ = __helpers.promoteIntLiteral(c_uint, 4294967295, .decimal);
pub const __INT32_MAX__ = __helpers.promoteIntLiteral(c_int, 2147483647, .decimal);
pub const __UINT64_TYPE__ = c_ulong;
pub const __UINT64_FMTo__ = "lo";
pub const __UINT64_FMTu__ = "lu";
pub const __UINT64_FMTx__ = "lx";
pub const __UINT64_FMTX__ = "lX";
pub const __UINT64_C_SUFFIX__ = @compileError("unable to translate macro: undefined identifier `UL`"); // <builtin>:163:9
pub const __UINT64_MAX__ = __helpers.promoteIntLiteral(c_ulong, 18446744073709551615, .decimal);
pub const __INT64_MAX__ = __helpers.promoteIntLiteral(c_long, 9223372036854775807, .decimal);
pub const __INT_LEAST8_TYPE__ = i8;
pub const __INT_LEAST8_MAX__ = @as(c_int, 127);
pub const __INT_LEAST8_WIDTH__ = @as(c_int, 8);
pub const INT_LEAST8_FMTd__ = "hhd";
pub const INT_LEAST8_FMTi__ = "hhi";
pub const __UINT_LEAST8_TYPE__ = u8;
pub const __UINT_LEAST8_MAX__ = @as(c_int, 255);
pub const UINT_LEAST8_FMTo__ = "hho";
pub const UINT_LEAST8_FMTu__ = "hhu";
pub const UINT_LEAST8_FMTx__ = "hhx";
pub const UINT_LEAST8_FMTX__ = "hhX";
pub const __INT_FAST8_TYPE__ = i8;
pub const __INT_FAST8_MAX__ = @as(c_int, 127);
pub const __INT_FAST8_WIDTH__ = @as(c_int, 8);
pub const INT_FAST8_FMTd__ = "hhd";
pub const INT_FAST8_FMTi__ = "hhi";
pub const __UINT_FAST8_TYPE__ = u8;
pub const __UINT_FAST8_MAX__ = @as(c_int, 255);
pub const UINT_FAST8_FMTo__ = "hho";
pub const UINT_FAST8_FMTu__ = "hhu";
pub const UINT_FAST8_FMTx__ = "hhx";
pub const UINT_FAST8_FMTX__ = "hhX";
pub const __INT_LEAST16_TYPE__ = c_short;
pub const __INT_LEAST16_MAX__ = @as(c_int, 32767);
pub const __INT_LEAST16_WIDTH__ = @as(c_int, 16);
pub const INT_LEAST16_FMTd__ = "hd";
pub const INT_LEAST16_FMTi__ = "hi";
pub const __UINT_LEAST16_TYPE__ = c_ushort;
pub const __UINT_LEAST16_MAX__ = __helpers.promoteIntLiteral(c_int, 65535, .decimal);
pub const UINT_LEAST16_FMTo__ = "ho";
pub const UINT_LEAST16_FMTu__ = "hu";
pub const UINT_LEAST16_FMTx__ = "hx";
pub const UINT_LEAST16_FMTX__ = "hX";
pub const __INT_FAST16_TYPE__ = c_short;
pub const __INT_FAST16_MAX__ = @as(c_int, 32767);
pub const __INT_FAST16_WIDTH__ = @as(c_int, 16);
pub const INT_FAST16_FMTd__ = "hd";
pub const INT_FAST16_FMTi__ = "hi";
pub const __UINT_FAST16_TYPE__ = c_ushort;
pub const __UINT_FAST16_MAX__ = __helpers.promoteIntLiteral(c_int, 65535, .decimal);
pub const UINT_FAST16_FMTo__ = "ho";
pub const UINT_FAST16_FMTu__ = "hu";
pub const UINT_FAST16_FMTx__ = "hx";
pub const UINT_FAST16_FMTX__ = "hX";
pub const __INT_LEAST32_TYPE__ = c_int;
pub const __INT_LEAST32_MAX__ = __helpers.promoteIntLiteral(c_int, 2147483647, .decimal);
pub const __INT_LEAST32_WIDTH__ = @as(c_int, 32);
pub const INT_LEAST32_FMTd__ = "d";
pub const INT_LEAST32_FMTi__ = "i";
pub const __UINT_LEAST32_TYPE__ = c_uint;
pub const __UINT_LEAST32_MAX__ = __helpers.promoteIntLiteral(c_uint, 4294967295, .decimal);
pub const UINT_LEAST32_FMTo__ = "o";
pub const UINT_LEAST32_FMTu__ = "u";
pub const UINT_LEAST32_FMTx__ = "x";
pub const UINT_LEAST32_FMTX__ = "X";
pub const __INT_FAST32_TYPE__ = c_int;
pub const __INT_FAST32_MAX__ = __helpers.promoteIntLiteral(c_int, 2147483647, .decimal);
pub const __INT_FAST32_WIDTH__ = @as(c_int, 32);
pub const INT_FAST32_FMTd__ = "d";
pub const INT_FAST32_FMTi__ = "i";
pub const __UINT_FAST32_TYPE__ = c_uint;
pub const __UINT_FAST32_MAX__ = __helpers.promoteIntLiteral(c_uint, 4294967295, .decimal);
pub const UINT_FAST32_FMTo__ = "o";
pub const UINT_FAST32_FMTu__ = "u";
pub const UINT_FAST32_FMTx__ = "x";
pub const UINT_FAST32_FMTX__ = "X";
pub const __INT_LEAST64_TYPE__ = c_long;
pub const __INT_LEAST64_MAX__ = __helpers.promoteIntLiteral(c_long, 9223372036854775807, .decimal);
pub const __INT_LEAST64_WIDTH__ = @as(c_int, 64);
pub const INT_LEAST64_FMTd__ = "ld";
pub const INT_LEAST64_FMTi__ = "li";
pub const __UINT_LEAST64_TYPE__ = c_ulong;
pub const __UINT_LEAST64_MAX__ = __helpers.promoteIntLiteral(c_ulong, 18446744073709551615, .decimal);
pub const UINT_LEAST64_FMTo__ = "lo";
pub const UINT_LEAST64_FMTu__ = "lu";
pub const UINT_LEAST64_FMTx__ = "lx";
pub const UINT_LEAST64_FMTX__ = "lX";
pub const __INT_FAST64_TYPE__ = c_long;
pub const __INT_FAST64_MAX__ = __helpers.promoteIntLiteral(c_long, 9223372036854775807, .decimal);
pub const __INT_FAST64_WIDTH__ = @as(c_int, 64);
pub const INT_FAST64_FMTd__ = "ld";
pub const INT_FAST64_FMTi__ = "li";
pub const __UINT_FAST64_TYPE__ = c_ulong;
pub const __UINT_FAST64_MAX__ = __helpers.promoteIntLiteral(c_ulong, 18446744073709551615, .decimal);
pub const UINT_FAST64_FMTo__ = "lo";
pub const UINT_FAST64_FMTu__ = "lu";
pub const UINT_FAST64_FMTx__ = "lx";
pub const UINT_FAST64_FMTX__ = "lX";
pub const __FLT16_DENORM_MIN__ = @as(f16, 5.9604644775390625e-8);
pub const __FLT16_HAS_DENORM__ = "";
pub const __FLT16_DIG__ = @as(c_int, 3);
pub const __FLT16_DECIMAL_DIG__ = @as(c_int, 5);
pub const __FLT16_EPSILON__ = @as(f16, 9.765625e-4);
pub const __FLT16_HAS_INFINITY__ = "";
pub const __FLT16_HAS_QUIET_NAN__ = "";
pub const __FLT16_MANT_DIG__ = @as(c_int, 11);
pub const __FLT16_MAX_10_EXP__ = @as(c_int, 4);
pub const __FLT16_MAX_EXP__ = @as(c_int, 16);
pub const __FLT16_MAX__ = @as(f16, 6.5504e+4);
pub const __FLT16_MIN_10_EXP__ = -@as(c_int, 4);
pub const __FLT16_MIN_EXP__ = -@as(c_int, 13);
pub const __FLT16_MIN__ = @as(f16, 6.103515625e-5);
pub const __FLT_DENORM_MIN__ = @as(f32, 1.40129846e-45);
pub const __FLT_HAS_DENORM__ = "";
pub const __FLT_DIG__ = @as(c_int, 6);
pub const __FLT_DECIMAL_DIG__ = @as(c_int, 9);
pub const __FLT_EPSILON__ = @as(f32, 1.19209290e-7);
pub const __FLT_HAS_INFINITY__ = "";
pub const __FLT_HAS_QUIET_NAN__ = "";
pub const __FLT_MANT_DIG__ = @as(c_int, 24);
pub const __FLT_MAX_10_EXP__ = @as(c_int, 38);
pub const __FLT_MAX_EXP__ = @as(c_int, 128);
pub const __FLT_MAX__ = @as(f32, 3.40282347e+38);
pub const __FLT_MIN_10_EXP__ = -@as(c_int, 37);
pub const __FLT_MIN_EXP__ = -@as(c_int, 125);
pub const __FLT_MIN__ = @as(f32, 1.17549435e-38);
pub const __DBL_DENORM_MIN__ = @as(f64, 4.9406564584124654e-324);
pub const __DBL_HAS_DENORM__ = "";
pub const __DBL_DIG__ = @as(c_int, 15);
pub const __DBL_DECIMAL_DIG__ = @as(c_int, 17);
pub const __DBL_EPSILON__ = @as(f64, 2.2204460492503131e-16);
pub const __DBL_HAS_INFINITY__ = "";
pub const __DBL_HAS_QUIET_NAN__ = "";
pub const __DBL_MANT_DIG__ = @as(c_int, 53);
pub const __DBL_MAX_10_EXP__ = @as(c_int, 308);
pub const __DBL_MAX_EXP__ = @as(c_int, 1024);
pub const __DBL_MAX__ = @as(f64, 1.7976931348623157e+308);
pub const __DBL_MIN_10_EXP__ = -@as(c_int, 307);
pub const __DBL_MIN_EXP__ = -@as(c_int, 1021);
pub const __DBL_MIN__ = @as(f64, 2.2250738585072014e-308);
pub const __LDBL_DENORM_MIN__ = @as(c_longdouble, 3.64519953188247460253e-4951);
pub const __LDBL_HAS_DENORM__ = "";
pub const __LDBL_DIG__ = @as(c_int, 18);
pub const __LDBL_DECIMAL_DIG__ = @as(c_int, 21);
pub const __LDBL_EPSILON__ = @as(c_longdouble, 1.08420217248550443401e-19);
pub const __LDBL_HAS_INFINITY__ = "";
pub const __LDBL_HAS_QUIET_NAN__ = "";
pub const __LDBL_MANT_DIG__ = @as(c_int, 64);
pub const __LDBL_MAX_10_EXP__ = @as(c_int, 4932);
pub const __LDBL_MAX_EXP__ = @as(c_int, 16384);
pub const __LDBL_MAX__ = @as(c_longdouble, 1.18973149535723176502e+4932);
pub const __LDBL_MIN_10_EXP__ = -@as(c_int, 4931);
pub const __LDBL_MIN_EXP__ = -@as(c_int, 16381);
pub const __LDBL_MIN__ = @as(c_longdouble, 3.36210314311209350626e-4932);
pub const __FLT_EVAL_METHOD__ = @as(c_int, 0);
pub const __FLT_RADIX__ = @as(c_int, 2);
pub const __DECIMAL_DIG__ = __LDBL_DECIMAL_DIG__;
pub const __pic__ = @as(c_int, 2);
pub const __PIC__ = @as(c_int, 2);
pub const __GLIBC_MINOR__ = @as(c_int, 38);
pub const _LIBCPP_ABI_VERSION = @as(c_int, 1);
pub const _LIBCPP_ABI_NAMESPACE = @compileError("unable to translate macro: undefined identifier `__1`"); // <command line>:3:9
pub const _LIBCPP_HAS_THREADS = @as(c_int, 1);
pub const _LIBCPP_HAS_MONOTONIC_CLOCK = @as(c_int, 1);
pub const _LIBCPP_HAS_TERMINAL = @as(c_int, 1);
pub const _LIBCPP_HAS_MUSL_LIBC = @as(c_int, 0);
pub const _LIBCXXABI_DISABLE_VISIBILITY_ANNOTATIONS = @as(c_int, 1);
pub const _LIBCPP_DISABLE_VISIBILITY_ANNOTATIONS = @as(c_int, 1);
pub const _LIBCPP_HAS_FILESYSTEM = @as(c_int, 1);
pub const _LIBCPP_HAS_RANDOM_DEVICE = @as(c_int, 1);
pub const _LIBCPP_HAS_LOCALIZATION = @as(c_int, 1);
pub const _LIBCPP_HAS_UNICODE = @as(c_int, 1);
pub const _LIBCPP_HAS_WIDE_CHARACTERS = @as(c_int, 1);
pub const _LIBCPP_HAS_NO_STD_MODULES = @as(c_int, 1);
pub const _LIBCPP_HAS_TIME_ZONE_DATABASE = @as(c_int, 1);
pub const _LIBCPP_PSTL_BACKEND_SERIAL = @as(c_int, 1);
pub const _LIBCPP_HARDENING_MODE = @compileError("unable to translate macro: undefined identifier `_LIBCPP_HARDENING_MODE_NONE`"); // <command line>:19:9
pub const JPH_CROSS_PLATFORM_DETERMINISTIC = "";
pub const JPH_ENABLE_ASSERTS = "";
pub const _LIBCPP___CONFIG = "";
pub const _LIBCPP___CONFIGURATION_ABI_H = "";
pub const _LIBCPP___CONFIGURATION_COMPILER_H = "";
pub const _LIBCPP_COMPILER_GCC = "";
pub const _LIBCPP_GCC_VER = (__GNUC__ * @as(c_int, 100)) + __GNUC_MINOR__;
pub const _LIBCPP___CONFIGURATION_PLATFORM_H = "";
pub const _LIBCPP_OBJECT_FORMAT_ELF = @as(c_int, 1);
pub const _FEATURES_H = @as(c_int, 1);
pub const __KERNEL_STRICT_NAMES = "";
pub inline fn __GNUC_PREREQ(maj: anytype, min: anytype) @TypeOf(((__GNUC__ << @as(c_int, 16)) + __GNUC_MINOR__) >= ((maj << @as(c_int, 16)) + min)) {
    _ = &maj;
    _ = &min;
    return ((__GNUC__ << @as(c_int, 16)) + __GNUC_MINOR__) >= ((maj << @as(c_int, 16)) + min);
}
pub inline fn __glibc_clang_prereq(maj: anytype, min: anytype) @TypeOf(@as(c_int, 0)) {
    _ = &maj;
    _ = &min;
    return @as(c_int, 0);
}
pub const __GLIBC_USE = @compileError("unable to translate macro: undefined identifier `__GLIBC_USE_`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/features.h:197:9
pub const _DEFAULT_SOURCE = @as(c_int, 1);
pub const __GLIBC_USE_ISOC2Y = @as(c_int, 0);
pub const __GLIBC_USE_ISOC23 = @as(c_int, 0);
pub const __USE_ISOC11 = @as(c_int, 1);
pub const __USE_POSIX_IMPLICITLY = @as(c_int, 1);
pub const _POSIX_SOURCE = @as(c_int, 1);
pub const _POSIX_C_SOURCE = @as(c_long, 202405);
pub const __USE_POSIX = @as(c_int, 1);
pub const __USE_POSIX2 = @as(c_int, 1);
pub const __USE_POSIX199309 = @as(c_int, 1);
pub const __USE_POSIX199506 = @as(c_int, 1);
pub const __USE_XOPEN2K = @as(c_int, 1);
pub const __USE_ISOC95 = @as(c_int, 1);
pub const __USE_ISOC99 = @as(c_int, 1);
pub const __USE_XOPEN2K8 = @as(c_int, 1);
pub const _ATFILE_SOURCE = @as(c_int, 1);
pub const __USE_XOPEN2K24 = @as(c_int, 1);
pub const __WORDSIZE = @as(c_int, 64);
pub const __WORDSIZE_TIME64_COMPAT32 = @as(c_int, 1);
pub const __SYSCALL_WORDSIZE = @as(c_int, 64);
pub const __TIMESIZE = __WORDSIZE;
pub const __USE_TIME_BITS64 = @as(c_int, 1);
pub const __USE_MISC = @as(c_int, 1);
pub const __USE_ATFILE = @as(c_int, 1);
pub const __USE_FORTIFY_LEVEL = @as(c_int, 0);
pub const __GLIBC_USE_DEPRECATED_GETS = @as(c_int, 0);
pub const __GLIBC_USE_DEPRECATED_SCANF = @as(c_int, 0);
pub const __GLIBC_USE_C23_STRTOL = @as(c_int, 0);
pub const _STDC_PREDEF_H = @as(c_int, 1);
pub const __STDC_IEC_559__ = @as(c_int, 1);
pub const __STDC_IEC_60559_BFP__ = @as(c_long, 201404);
pub const __STDC_IEC_559_COMPLEX__ = @as(c_int, 1);
pub const __STDC_IEC_60559_COMPLEX__ = @as(c_long, 201404);
pub const __STDC_ISO_10646__ = @as(c_long, 201706);
pub const __GNU_LIBRARY__ = @as(c_int, 6);
pub const __GLIBC__ = @as(c_int, 2);
pub inline fn __GLIBC_PREREQ(maj: anytype, min: anytype) @TypeOf(((__GLIBC__ << @as(c_int, 16)) + __GLIBC_MINOR__) >= ((maj << @as(c_int, 16)) + min)) {
    _ = &maj;
    _ = &min;
    return ((__GLIBC__ << @as(c_int, 16)) + __GLIBC_MINOR__) >= ((maj << @as(c_int, 16)) + min);
}
pub const _SYS_CDEFS_H = @as(c_int, 1);
pub const __glibc_has_attribute = @compileError("unable to translate macro: undefined identifier `__has_attribute`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:45:10
pub inline fn __glibc_has_builtin(name: anytype) @TypeOf(__builtin.has_builtin(name)) {
    _ = &name;
    return __builtin.has_builtin(name);
}
pub const __glibc_has_extension = @compileError("unable to translate macro: undefined identifier `__has_extension`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:55:10
pub const __LEAF = @compileError("unable to translate macro: undefined identifier `__leaf__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:65:11
pub const __LEAF_ATTR = @compileError("unable to translate macro: undefined identifier `__leaf__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:66:11
pub const __THROW = @compileError("unable to translate macro: undefined identifier `__nothrow__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:79:11
pub const __THROWNL = @compileError("unable to translate macro: undefined identifier `__nothrow__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:80:11
pub const __NTH = @compileError("unable to translate macro: undefined identifier `__nothrow__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:81:11
pub const __NTHNL = @compileError("unable to translate macro: undefined identifier `__nothrow__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:82:11
pub const __COLD = @compileError("unable to translate macro: undefined identifier `__cold__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:102:11
pub inline fn __P(args: anytype) @TypeOf(args) {
    _ = &args;
    return args;
}
pub inline fn __PMT(args: anytype) @TypeOf(args) {
    _ = &args;
    return args;
}
pub const __CONCAT = @compileError("unable to translate C expr: unexpected token '##'"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:131:9
pub const __STRING = @compileError("unable to translate C expr: unexpected token ''"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:132:9
pub const __ptr_t = ?*anyopaque;
pub const __BEGIN_DECLS = "";
pub const __END_DECLS = "";
pub const __attribute_overloadable__ = "";
pub inline fn __bos(ptr: anytype) @TypeOf(__builtin.object_size(ptr, __USE_FORTIFY_LEVEL > @as(c_int, 1))) {
    _ = &ptr;
    return __builtin.object_size(ptr, __USE_FORTIFY_LEVEL > @as(c_int, 1));
}
pub inline fn __bos0(ptr: anytype) @TypeOf(__builtin.object_size(ptr, @as(c_int, 0))) {
    _ = &ptr;
    return __builtin.object_size(ptr, @as(c_int, 0));
}
pub inline fn __glibc_objsize0(__o: anytype) @TypeOf(__bos0(__o)) {
    _ = &__o;
    return __bos0(__o);
}
pub inline fn __glibc_objsize(__o: anytype) @TypeOf(__bos(__o)) {
    _ = &__o;
    return __bos(__o);
}
pub const __warnattr = @compileError("unable to translate macro: undefined identifier `__warning__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:366:10
pub const __errordecl = @compileError("unable to translate macro: undefined identifier `__error__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:367:10
pub const __flexarr = @compileError("unable to translate C expr: unexpected token '['"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:379:10
pub const __glibc_c99_flexarr_available = @as(c_int, 1);
pub const __REDIRECT = @compileError("unable to translate C expr: unexpected token ''"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:410:10
pub const __REDIRECT_NTH = @compileError("unable to translate C expr: unexpected token ''"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:417:11
pub const __REDIRECT_NTHNL = @compileError("unable to translate C expr: unexpected token ''"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:419:11
pub const __ASMNAME = @compileError("unable to translate macro: undefined identifier `__USER_LABEL_PREFIX__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:422:10
pub const __ASMNAME2 = @compileError("unable to translate C expr: unexpected token ''"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:423:10
pub const __REDIRECT_FORTIFY = __REDIRECT;
pub const __REDIRECT_FORTIFY_NTH = __REDIRECT_NTH;
pub const __attribute_malloc__ = @compileError("unable to translate macro: undefined identifier `__malloc__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:452:10
pub const __attribute_alloc_size__ = @compileError("unable to translate macro: undefined identifier `__alloc_size__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:460:10
pub const __attribute_alloc_align__ = @compileError("unable to translate macro: undefined identifier `__alloc_align__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:469:10
pub const __attribute_pure__ = @compileError("unable to translate macro: undefined identifier `__pure__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:479:10
pub const __attribute_const__ = @compileError("unable to translate C expr: unexpected token '__attribute__'"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:486:10
pub const __attribute_maybe_unused__ = @compileError("unable to translate macro: undefined identifier `__unused__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:492:10
pub const __attribute_used__ = @compileError("unable to translate macro: undefined identifier `__used__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:501:10
pub const __attribute_noinline__ = @compileError("unable to translate macro: undefined identifier `__noinline__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:502:10
pub const __attribute_deprecated__ = @compileError("unable to translate macro: undefined identifier `__deprecated__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:510:10
pub const __attribute_deprecated_msg__ = @compileError("unable to translate macro: undefined identifier `__deprecated__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:520:10
pub const __attribute_format_arg__ = @compileError("unable to translate macro: undefined identifier `__format_arg__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:533:10
pub const __attribute_format_strfmon__ = @compileError("unable to translate macro: undefined identifier `__format__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:543:10
pub const __attribute_nonnull__ = @compileError("unable to translate macro: undefined identifier `__nonnull__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:555:11
pub inline fn __nonnull(params: anytype) @TypeOf(__attribute_nonnull__(params)) {
    _ = &params;
    return __attribute_nonnull__(params);
}
pub const __returns_nonnull = @compileError("unable to translate macro: undefined identifier `__returns_nonnull__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:568:10
pub const __attribute_warn_unused_result__ = @compileError("unable to translate macro: undefined identifier `__warn_unused_result__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:577:10
pub const __wur = "";
pub const __always_inline = @compileError("unable to translate macro: undefined identifier `__always_inline__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:595:10
pub const __attribute_artificial__ = @compileError("unable to translate macro: undefined identifier `__artificial__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:604:10
pub const __extern_inline = @compileError("unable to translate C expr: unexpected token 'extern'"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:626:11
pub const __extern_always_inline = @compileError("unable to translate C expr: unexpected token 'extern'"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:627:11
pub const __fortify_function = __extern_always_inline ++ __attribute_artificial__;
pub const __va_arg_pack = @compileError("unable to translate macro: undefined identifier `__builtin_va_arg_pack`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:638:10
pub const __va_arg_pack_len = @compileError("unable to translate macro: undefined identifier `__builtin_va_arg_pack_len`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:639:10
pub const __restrict_arr = @compileError("unable to translate C expr: unexpected token '__restrict'"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:666:10
pub inline fn __glibc_unlikely(cond: anytype) @TypeOf(__builtin.expect(cond, @as(c_int, 0))) {
    _ = &cond;
    return __builtin.expect(cond, @as(c_int, 0));
}
pub inline fn __glibc_likely(cond: anytype) @TypeOf(__builtin.expect(cond, @as(c_int, 1))) {
    _ = &cond;
    return __builtin.expect(cond, @as(c_int, 1));
}
pub const __attribute_nonstring__ = "";
pub inline fn __attribute_copy__(arg: anytype) void {
    _ = &arg;
    return;
}
pub const __LDOUBLE_REDIRECTS_TO_FLOAT128_ABI = @as(c_int, 0);
pub const __LDBL_REDIR1 = @compileError("unable to translate C expr: unexpected token ''"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:788:10
pub const __LDBL_REDIR = @compileError("unable to translate C expr: unexpected token ''"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:789:10
pub const __LDBL_REDIR1_NTH = @compileError("unable to translate C expr: unexpected token ''"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:790:10
pub const __LDBL_REDIR_NTH = @compileError("unable to translate C expr: unexpected token ''"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:791:10
pub inline fn __LDBL_REDIR2_DECL(name: anytype) void {
    _ = &name;
    return;
}
pub inline fn __LDBL_REDIR_DECL(name: anytype) void {
    _ = &name;
    return;
}
pub inline fn __REDIRECT_LDBL(name: anytype, proto: anytype, alias: anytype) @TypeOf(__REDIRECT(name, proto, alias)) {
    _ = &name;
    _ = &proto;
    _ = &alias;
    return __REDIRECT(name, proto, alias);
}
pub inline fn __REDIRECT_NTH_LDBL(name: anytype, proto: anytype, alias: anytype) @TypeOf(__REDIRECT_NTH(name, proto, alias)) {
    _ = &name;
    _ = &proto;
    _ = &alias;
    return __REDIRECT_NTH(name, proto, alias);
}
pub const __glibc_macro_warning1 = @compileError("unable to translate macro: undefined identifier `_Pragma`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:807:10
pub const __glibc_macro_warning = @compileError("unable to translate macro: undefined identifier `GCC`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:808:10
pub const __HAVE_GENERIC_SELECTION = @as(c_int, 1);
pub const __glibc_const_generic = @compileError("unable to translate C expr: unexpected token '_Generic'"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:837:10
pub inline fn __fortified_attr_access(a: anytype, o: anytype, s: anytype) void {
    _ = &a;
    _ = &o;
    _ = &s;
    return;
}
pub inline fn __attr_access(x: anytype) void {
    _ = &x;
    return;
}
pub inline fn __attr_access_none(argno: anytype) void {
    _ = &argno;
    return;
}
pub inline fn __attr_dealloc(dealloc: anytype, argno: anytype) void {
    _ = &dealloc;
    _ = &argno;
    return;
}
pub const __attr_dealloc_free = "";
pub const __attribute_returns_twice__ = @compileError("unable to translate macro: undefined identifier `__returns_twice__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:884:10
pub const __attribute_struct_may_alias__ = @compileError("unable to translate macro: undefined identifier `__may_alias__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/sys/cdefs.h:893:10
pub const __stub___compat_bdflush = "";
pub const __stub_chflags = "";
pub const __stub_fchflags = "";
pub const __stub_gtty = "";
pub const __stub_revoke = "";
pub const __stub_setlogin = "";
pub const __stub_sigreturn = "";
pub const __stub_stty = "";
pub inline fn _LIBCPP_GLIBC_PREREQ(a: anytype, b: anytype) @TypeOf(__GLIBC_PREREQ(a, b)) {
    _ = &a;
    _ = &b;
    return __GLIBC_PREREQ(a, b);
}
pub const _LIBCPP_LITTLE_ENDIAN = "";
pub const _LIBCPP_ABI_ITANIUM = "";
pub const _LIBCPP_DEPRECATED_ABI_LEGACY_LIBRARY_DEFINITIONS_FOR_INLINE_FUNCTIONS = "";
pub const _LIBCPP_ABI_LLVM18_NO_UNIQUE_ADDRESS = @compileError("unable to translate macro: undefined identifier `__abi_tag__`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libcxx/include/__configuration/abi.h:121:9
pub const _LIBCPP___CONFIGURATION_AVAILABILITY_H = "";
pub const _LIBCPP___CONFIGURATION_LANGUAGE_H = "";
pub const _LIBCPP_HAS_RTTI = @as(c_int, 0);
pub const _LIBCPP_HAS_EXCEPTIONS = @as(c_int, 0);
pub const _LIBCPP_HAS_VENDOR_AVAILABILITY_ANNOTATIONS = @as(c_int, 0);
pub const _LIBCPP_INTRODUCED_IN_LLVM_21 = @as(c_int, 1);
pub const _LIBCPP_INTRODUCED_IN_LLVM_21_ATTRIBUTE = "";
pub const _LIBCPP_INTRODUCED_IN_LLVM_20 = @as(c_int, 1);
pub const _LIBCPP_INTRODUCED_IN_LLVM_20_ATTRIBUTE = "";
pub const _LIBCPP_INTRODUCED_IN_LLVM_19 = @as(c_int, 1);
pub const _LIBCPP_INTRODUCED_IN_LLVM_19_ATTRIBUTE = "";
pub const _LIBCPP_INTRODUCED_IN_LLVM_18 = @as(c_int, 1);
pub const _LIBCPP_INTRODUCED_IN_LLVM_18_ATTRIBUTE = "";
pub const _LIBCPP_INTRODUCED_IN_LLVM_16 = @as(c_int, 1);
pub const _LIBCPP_INTRODUCED_IN_LLVM_16_ATTRIBUTE = "";
pub const _LIBCPP_INTRODUCED_IN_LLVM_15 = @as(c_int, 1);
pub const _LIBCPP_INTRODUCED_IN_LLVM_15_ATTRIBUTE = "";
pub const _LIBCPP_INTRODUCED_IN_LLVM_14 = @as(c_int, 1);
pub const _LIBCPP_INTRODUCED_IN_LLVM_14_ATTRIBUTE = "";
pub const _LIBCPP_INTRODUCED_IN_LLVM_12 = @as(c_int, 1);
pub const _LIBCPP_INTRODUCED_IN_LLVM_12_ATTRIBUTE = "";
pub const _LIBCPP_INTRODUCED_IN_LLVM_11 = @as(c_int, 1);
pub const _LIBCPP_INTRODUCED_IN_LLVM_11_ATTRIBUTE = "";
pub const _LIBCPP_INTRODUCED_IN_LLVM_9 = @as(c_int, 1);
pub const _LIBCPP_INTRODUCED_IN_LLVM_9_ATTRIBUTE = "";
pub const _LIBCPP_INTRODUCED_IN_LLVM_9_ATTRIBUTE_PUSH = "";
pub const _LIBCPP_INTRODUCED_IN_LLVM_9_ATTRIBUTE_POP = "";
pub const _LIBCPP_AVAILABILITY_HAS_FILESYSTEM_LIBRARY = _LIBCPP_INTRODUCED_IN_LLVM_9;
pub const _LIBCPP_AVAILABILITY_FILESYSTEM_LIBRARY = "";
pub const _LIBCPP_AVAILABILITY_FILESYSTEM_LIBRARY_PUSH = "";
pub const _LIBCPP_AVAILABILITY_FILESYSTEM_LIBRARY_POP = "";
pub const _LIBCPP_AVAILABILITY_HAS_SYNC = _LIBCPP_INTRODUCED_IN_LLVM_11;
pub const _LIBCPP_AVAILABILITY_SYNC = "";
pub const _LIBCPP_AVAILABILITY_HAS_ADDITIONAL_IOSTREAM_EXPLICIT_INSTANTIATIONS_1 = @as(c_int, 0);
pub const _LIBCPP_AVAILABILITY_HAS_TO_CHARS_FLOATING_POINT = _LIBCPP_INTRODUCED_IN_LLVM_14;
pub const _LIBCPP_AVAILABILITY_TO_CHARS_FLOATING_POINT = "";
pub const _LIBCPP_AVAILABILITY_HAS_VERBOSE_ABORT = _LIBCPP_INTRODUCED_IN_LLVM_15;
pub const _LIBCPP_AVAILABILITY_VERBOSE_ABORT = "";
pub const _LIBCPP_AVAILABILITY_HAS_PMR = _LIBCPP_INTRODUCED_IN_LLVM_16;
pub const _LIBCPP_AVAILABILITY_PMR = "";
pub const _LIBCPP_AVAILABILITY_HAS_PRINT = _LIBCPP_INTRODUCED_IN_LLVM_18;
pub const _LIBCPP_AVAILABILITY_PRINT = "";
pub const _LIBCPP_AVAILABILITY_HAS_TZDB = _LIBCPP_INTRODUCED_IN_LLVM_19;
pub const _LIBCPP_AVAILABILITY_TZDB = "";
pub const _LIBCPP_AVAILABILITY_HAS_BAD_FUNCTION_CALL_KEY_FUNCTION = _LIBCPP_INTRODUCED_IN_LLVM_19;
pub const _LIBCPP_AVAILABILITY_BAD_FUNCTION_CALL_KEY_FUNCTION = "";
pub const _LIBCPP_AVAILABILITY_HAS_BAD_EXPECTED_ACCESS_KEY_FUNCTION = _LIBCPP_INTRODUCED_IN_LLVM_19;
pub const _LIBCPP_AVAILABILITY_BAD_EXPECTED_ACCESS_KEY_FUNCTION = "";
pub const _LIBCPP_AVAILABILITY_HAS_FROM_CHARS_FLOATING_POINT = _LIBCPP_INTRODUCED_IN_LLVM_20;
pub const _LIBCPP_AVAILABILITY_FROM_CHARS_FLOATING_POINT = "";
pub const _LIBCPP_AVAILABILITY_HAS_HASH_MEMORY = _LIBCPP_INTRODUCED_IN_LLVM_21;
pub const _LIBCPP_AVAILABILITY_HAS_BAD_FUNCTION_CALL_GOOD_WHAT_MESSAGE = _LIBCPP_INTRODUCED_IN_LLVM_21;
pub const _LIBCPP_AVAILABILITY_HAS_INIT_PRIMARY_EXCEPTION = @as(c_int, 0);
pub const _LIBCPP_AVAILABILITY_INIT_PRIMARY_EXCEPTION = "";
pub const __need_size_t = "";
pub const __need_wchar_t = "";
pub const __need_NULL = "";
pub const __STDC_VERSION_STDDEF_H__ = @as(c_long, 202311);
pub const NULL = __helpers.cast(?*anyopaque, @as(c_int, 0));
pub const offsetof = @compileError("unable to translate macro: undefined identifier `__builtin_offsetof`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/compiler/aro/include/stddef.h:18:9
pub const _STDLIB_H = @as(c_int, 1);
pub const WNOHANG = @as(c_int, 1);
pub const WUNTRACED = @as(c_int, 2);
pub const WSTOPPED = @as(c_int, 2);
pub const WEXITED = @as(c_int, 4);
pub const WCONTINUED = @as(c_int, 8);
pub const WNOWAIT = __helpers.promoteIntLiteral(c_int, 0x01000000, .hex);
pub const __WNOTHREAD = __helpers.promoteIntLiteral(c_int, 0x20000000, .hex);
pub const __WALL = __helpers.promoteIntLiteral(c_int, 0x40000000, .hex);
pub const __WCLONE = __helpers.promoteIntLiteral(c_int, 0x80000000, .hex);
pub inline fn __WEXITSTATUS(status: anytype) @TypeOf((status & __helpers.promoteIntLiteral(c_int, 0xff00, .hex)) >> @as(c_int, 8)) {
    _ = &status;
    return (status & __helpers.promoteIntLiteral(c_int, 0xff00, .hex)) >> @as(c_int, 8);
}
pub inline fn __WTERMSIG(status: anytype) @TypeOf(status & @as(c_int, 0x7f)) {
    _ = &status;
    return status & @as(c_int, 0x7f);
}
pub inline fn __WSTOPSIG(status: anytype) @TypeOf(__WEXITSTATUS(status)) {
    _ = &status;
    return __WEXITSTATUS(status);
}
pub inline fn __WIFEXITED(status: anytype) @TypeOf(__WTERMSIG(status) == @as(c_int, 0)) {
    _ = &status;
    return __WTERMSIG(status) == @as(c_int, 0);
}
pub inline fn __WIFSIGNALED(status: anytype) @TypeOf((__helpers.cast(i8, (status & @as(c_int, 0x7f)) + @as(c_int, 1)) >> @as(c_int, 1)) > @as(c_int, 0)) {
    _ = &status;
    return (__helpers.cast(i8, (status & @as(c_int, 0x7f)) + @as(c_int, 1)) >> @as(c_int, 1)) > @as(c_int, 0);
}
pub inline fn __WIFSTOPPED(status: anytype) @TypeOf((status & @as(c_int, 0xff)) == @as(c_int, 0x7f)) {
    _ = &status;
    return (status & @as(c_int, 0xff)) == @as(c_int, 0x7f);
}
pub inline fn __WIFCONTINUED(status: anytype) @TypeOf(status == __W_CONTINUED) {
    _ = &status;
    return status == __W_CONTINUED;
}
pub inline fn __WCOREDUMP(status: anytype) @TypeOf(status & __WCOREFLAG) {
    _ = &status;
    return status & __WCOREFLAG;
}
pub inline fn __W_EXITCODE(ret: anytype, sig: anytype) @TypeOf((ret << @as(c_int, 8)) | sig) {
    _ = &ret;
    _ = &sig;
    return (ret << @as(c_int, 8)) | sig;
}
pub inline fn __W_STOPCODE(sig: anytype) @TypeOf((sig << @as(c_int, 8)) | @as(c_int, 0x7f)) {
    _ = &sig;
    return (sig << @as(c_int, 8)) | @as(c_int, 0x7f);
}
pub const __W_CONTINUED = __helpers.promoteIntLiteral(c_int, 0xffff, .hex);
pub const __WCOREFLAG = @as(c_int, 0x80);
pub inline fn WEXITSTATUS(status: anytype) @TypeOf(__WEXITSTATUS(status)) {
    _ = &status;
    return __WEXITSTATUS(status);
}
pub inline fn WTERMSIG(status: anytype) @TypeOf(__WTERMSIG(status)) {
    _ = &status;
    return __WTERMSIG(status);
}
pub inline fn WSTOPSIG(status: anytype) @TypeOf(__WSTOPSIG(status)) {
    _ = &status;
    return __WSTOPSIG(status);
}
pub inline fn WIFEXITED(status: anytype) @TypeOf(__WIFEXITED(status)) {
    _ = &status;
    return __WIFEXITED(status);
}
pub inline fn WIFSIGNALED(status: anytype) @TypeOf(__WIFSIGNALED(status)) {
    _ = &status;
    return __WIFSIGNALED(status);
}
pub inline fn WIFSTOPPED(status: anytype) @TypeOf(__WIFSTOPPED(status)) {
    _ = &status;
    return __WIFSTOPPED(status);
}
pub inline fn WIFCONTINUED(status: anytype) @TypeOf(__WIFCONTINUED(status)) {
    _ = &status;
    return __WIFCONTINUED(status);
}
pub const _BITS_FLOATN_H = "";
pub const __HAVE_FLOAT128 = @as(c_int, 1);
pub const __HAVE_DISTINCT_FLOAT128 = @as(c_int, 1);
pub const __HAVE_FLOAT64X = @as(c_int, 1);
pub const __HAVE_FLOAT64X_LONG_DOUBLE = @as(c_int, 1);
pub const __f128 = @compileError("unable to translate macro: undefined identifier `f128`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/x86-linux-gnu/bits/floatn.h:72:12
pub const __CFLOAT128 = @compileError("unable to translate: invalid numeric type"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/x86-linux-gnu/bits/floatn.h:86:12
pub const _BITS_FLOATN_COMMON_H = "";
pub const __HAVE_FLOAT16 = @as(c_int, 0);
pub const __HAVE_FLOAT32 = @as(c_int, 1);
pub const __HAVE_FLOAT64 = @as(c_int, 1);
pub const __HAVE_FLOAT32X = @as(c_int, 1);
pub const __HAVE_FLOAT128X = @as(c_int, 0);
pub const __HAVE_DISTINCT_FLOAT16 = __HAVE_FLOAT16;
pub const __HAVE_DISTINCT_FLOAT32 = @as(c_int, 0);
pub const __HAVE_DISTINCT_FLOAT64 = @as(c_int, 0);
pub const __HAVE_DISTINCT_FLOAT32X = @as(c_int, 0);
pub const __HAVE_DISTINCT_FLOAT64X = @as(c_int, 0);
pub const __HAVE_DISTINCT_FLOAT128X = __HAVE_FLOAT128X;
pub const __HAVE_FLOAT128_UNLIKE_LDBL = (__HAVE_DISTINCT_FLOAT128 != 0) and (__LDBL_MANT_DIG__ != @as(c_int, 113));
pub const __HAVE_FLOATN_NOT_TYPEDEF = @as(c_int, 1);
pub const __f32 = @compileError("unable to translate macro: undefined identifier `f32`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/bits/floatn-common.h:93:12
pub const __f64 = @compileError("unable to translate macro: undefined identifier `f64`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/bits/floatn-common.h:105:12
pub const __f32x = @compileError("unable to translate macro: undefined identifier `f32x`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/bits/floatn-common.h:113:12
pub const __f64x = @compileError("unable to translate macro: undefined identifier `f64x`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/bits/floatn-common.h:125:12
pub const __CFLOAT32 = @compileError("unable to translate: invalid numeric type"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/bits/floatn-common.h:151:12
pub const __CFLOAT64 = @compileError("unable to translate: invalid numeric type"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/bits/floatn-common.h:163:12
pub const __CFLOAT32X = @compileError("unable to translate: invalid numeric type"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/bits/floatn-common.h:171:12
pub const __CFLOAT64X = @compileError("unable to translate: invalid numeric type"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/bits/floatn-common.h:183:12
pub const __ldiv_t_defined = @as(c_int, 1);
pub const __lldiv_t_defined = @as(c_int, 1);
pub const RAND_MAX = __helpers.promoteIntLiteral(c_int, 2147483647, .decimal);
pub const EXIT_FAILURE = @as(c_int, 1);
pub const EXIT_SUCCESS = @as(c_int, 0);
pub const MB_CUR_MAX = __ctype_get_mb_cur_max();
pub const _SYS_TYPES_H = @as(c_int, 1);
pub const _BITS_TYPES_H = @as(c_int, 1);
pub const __S16_TYPE = c_short;
pub const __U16_TYPE = c_ushort;
pub const __S32_TYPE = c_int;
pub const __U32_TYPE = c_uint;
pub const __SLONGWORD_TYPE = c_long;
pub const __ULONGWORD_TYPE = c_ulong;
pub const __SQUAD_TYPE = c_long;
pub const __UQUAD_TYPE = c_ulong;
pub const __SWORD_TYPE = c_long;
pub const __UWORD_TYPE = c_ulong;
pub const __SLONG32_TYPE = c_int;
pub const __ULONG32_TYPE = c_uint;
pub const __S64_TYPE = c_long;
pub const __U64_TYPE = c_ulong;
pub const _BITS_TYPESIZES_H = @as(c_int, 1);
pub const __SYSCALL_SLONG_TYPE = __SLONGWORD_TYPE;
pub const __SYSCALL_ULONG_TYPE = __ULONGWORD_TYPE;
pub const __DEV_T_TYPE = __UQUAD_TYPE;
pub const __UID_T_TYPE = __U32_TYPE;
pub const __GID_T_TYPE = __U32_TYPE;
pub const __INO_T_TYPE = __SYSCALL_ULONG_TYPE;
pub const __INO64_T_TYPE = __UQUAD_TYPE;
pub const __MODE_T_TYPE = __U32_TYPE;
pub const __NLINK_T_TYPE = __SYSCALL_ULONG_TYPE;
pub const __FSWORD_T_TYPE = __SYSCALL_SLONG_TYPE;
pub const __OFF_T_TYPE = __SYSCALL_SLONG_TYPE;
pub const __OFF64_T_TYPE = __SQUAD_TYPE;
pub const __PID_T_TYPE = __S32_TYPE;
pub const __RLIM_T_TYPE = __SYSCALL_ULONG_TYPE;
pub const __RLIM64_T_TYPE = __UQUAD_TYPE;
pub const __BLKCNT_T_TYPE = __SYSCALL_SLONG_TYPE;
pub const __BLKCNT64_T_TYPE = __SQUAD_TYPE;
pub const __FSBLKCNT_T_TYPE = __SYSCALL_ULONG_TYPE;
pub const __FSBLKCNT64_T_TYPE = __UQUAD_TYPE;
pub const __FSFILCNT_T_TYPE = __SYSCALL_ULONG_TYPE;
pub const __FSFILCNT64_T_TYPE = __UQUAD_TYPE;
pub const __ID_T_TYPE = __U32_TYPE;
pub const __CLOCK_T_TYPE = __SYSCALL_SLONG_TYPE;
pub const __TIME_T_TYPE = __SYSCALL_SLONG_TYPE;
pub const __USECONDS_T_TYPE = __U32_TYPE;
pub const __SUSECONDS_T_TYPE = __SYSCALL_SLONG_TYPE;
pub const __SUSECONDS64_T_TYPE = __SQUAD_TYPE;
pub const __DADDR_T_TYPE = __S32_TYPE;
pub const __KEY_T_TYPE = __S32_TYPE;
pub const __CLOCKID_T_TYPE = __S32_TYPE;
pub const __TIMER_T_TYPE = ?*anyopaque;
pub const __BLKSIZE_T_TYPE = __SYSCALL_SLONG_TYPE;
pub const __FSID_T_TYPE = @compileError("unable to translate macro: undefined identifier `__val`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/x86-linux-gnu/bits/typesizes.h:73:9
pub const __SSIZE_T_TYPE = __SWORD_TYPE;
pub const __CPU_MASK_TYPE = __SYSCALL_ULONG_TYPE;
pub const __OFF_T_MATCHES_OFF64_T = @as(c_int, 1);
pub const __INO_T_MATCHES_INO64_T = @as(c_int, 1);
pub const __RLIM_T_MATCHES_RLIM64_T = @as(c_int, 1);
pub const __STATFS_MATCHES_STATFS64 = @as(c_int, 1);
pub const __KERNEL_OLD_TIMEVAL_MATCHES_TIMEVAL64 = @as(c_int, 1);
pub const __FD_SETSIZE = @as(c_int, 1024);
pub const _BITS_TIME64_H = @as(c_int, 1);
pub const __TIME64_T_TYPE = __TIME_T_TYPE;
pub const __u_char_defined = "";
pub const __ino_t_defined = "";
pub const __dev_t_defined = "";
pub const __gid_t_defined = "";
pub const __mode_t_defined = "";
pub const __nlink_t_defined = "";
pub const __uid_t_defined = "";
pub const __off_t_defined = "";
pub const __pid_t_defined = "";
pub const __id_t_defined = "";
pub const __ssize_t_defined = "";
pub const __daddr_t_defined = "";
pub const __key_t_defined = "";
pub const __clock_t_defined = @as(c_int, 1);
pub const __clockid_t_defined = @as(c_int, 1);
pub const __time_t_defined = @as(c_int, 1);
pub const __timer_t_defined = @as(c_int, 1);
pub const _BITS_STDINT_INTN_H = @as(c_int, 1);
pub const __BIT_TYPES_DEFINED__ = @as(c_int, 1);
pub const _ENDIAN_H = @as(c_int, 1);
pub const _BITS_ENDIAN_H = @as(c_int, 1);
pub const __LITTLE_ENDIAN = @as(c_int, 1234);
pub const __BIG_ENDIAN = @as(c_int, 4321);
pub const __PDP_ENDIAN = @as(c_int, 3412);
pub const _BITS_ENDIANNESS_H = @as(c_int, 1);
pub const __BYTE_ORDER = __LITTLE_ENDIAN;
pub const __FLOAT_WORD_ORDER = __BYTE_ORDER;
pub inline fn __LONG_LONG_PAIR(HI: anytype, LO: anytype) @TypeOf(HI) {
    _ = &HI;
    _ = &LO;
    return blk: {
        _ = &LO;
        break :blk HI;
    };
}
pub const LITTLE_ENDIAN = __LITTLE_ENDIAN;
pub const BIG_ENDIAN = __BIG_ENDIAN;
pub const PDP_ENDIAN = __PDP_ENDIAN;
pub const BYTE_ORDER = __BYTE_ORDER;
pub const _BITS_BYTESWAP_H = @as(c_int, 1);
pub inline fn __bswap_constant_16(x: anytype) __uint16_t {
    _ = &x;
    return __helpers.cast(__uint16_t, ((x >> @as(c_int, 8)) & @as(c_int, 0xff)) | ((x & @as(c_int, 0xff)) << @as(c_int, 8)));
}
pub inline fn __bswap_constant_32(x: anytype) @TypeOf(((((x & __helpers.promoteIntLiteral(c_uint, 0xff000000, .hex)) >> @as(c_int, 24)) | ((x & __helpers.promoteIntLiteral(c_uint, 0x00ff0000, .hex)) >> @as(c_int, 8))) | ((x & @as(c_uint, 0x0000ff00)) << @as(c_int, 8))) | ((x & @as(c_uint, 0x000000ff)) << @as(c_int, 24))) {
    _ = &x;
    return ((((x & __helpers.promoteIntLiteral(c_uint, 0xff000000, .hex)) >> @as(c_int, 24)) | ((x & __helpers.promoteIntLiteral(c_uint, 0x00ff0000, .hex)) >> @as(c_int, 8))) | ((x & @as(c_uint, 0x0000ff00)) << @as(c_int, 8))) | ((x & @as(c_uint, 0x000000ff)) << @as(c_int, 24));
}
pub inline fn __bswap_constant_64(x: anytype) @TypeOf(((((((((x & @as(c_ulonglong, 0xff00000000000000)) >> @as(c_int, 56)) | ((x & @as(c_ulonglong, 0x00ff000000000000)) >> @as(c_int, 40))) | ((x & @as(c_ulonglong, 0x0000ff0000000000)) >> @as(c_int, 24))) | ((x & @as(c_ulonglong, 0x000000ff00000000)) >> @as(c_int, 8))) | ((x & @as(c_ulonglong, 0x00000000ff000000)) << @as(c_int, 8))) | ((x & @as(c_ulonglong, 0x0000000000ff0000)) << @as(c_int, 24))) | ((x & @as(c_ulonglong, 0x000000000000ff00)) << @as(c_int, 40))) | ((x & @as(c_ulonglong, 0x00000000000000ff)) << @as(c_int, 56))) {
    _ = &x;
    return ((((((((x & @as(c_ulonglong, 0xff00000000000000)) >> @as(c_int, 56)) | ((x & @as(c_ulonglong, 0x00ff000000000000)) >> @as(c_int, 40))) | ((x & @as(c_ulonglong, 0x0000ff0000000000)) >> @as(c_int, 24))) | ((x & @as(c_ulonglong, 0x000000ff00000000)) >> @as(c_int, 8))) | ((x & @as(c_ulonglong, 0x00000000ff000000)) << @as(c_int, 8))) | ((x & @as(c_ulonglong, 0x0000000000ff0000)) << @as(c_int, 24))) | ((x & @as(c_ulonglong, 0x000000000000ff00)) << @as(c_int, 40))) | ((x & @as(c_ulonglong, 0x00000000000000ff)) << @as(c_int, 56));
}
pub const _BITS_UINTN_IDENTITY_H = @as(c_int, 1);
pub inline fn htobe16(x: anytype) @TypeOf(__bswap_16(x)) {
    _ = &x;
    return __bswap_16(x);
}
pub inline fn htole16(x: anytype) @TypeOf(__uint16_identity(x)) {
    _ = &x;
    return __uint16_identity(x);
}
pub inline fn be16toh(x: anytype) @TypeOf(__bswap_16(x)) {
    _ = &x;
    return __bswap_16(x);
}
pub inline fn le16toh(x: anytype) @TypeOf(__uint16_identity(x)) {
    _ = &x;
    return __uint16_identity(x);
}
pub inline fn htobe32(x: anytype) @TypeOf(__bswap_32(x)) {
    _ = &x;
    return __bswap_32(x);
}
pub inline fn htole32(x: anytype) @TypeOf(__uint32_identity(x)) {
    _ = &x;
    return __uint32_identity(x);
}
pub inline fn be32toh(x: anytype) @TypeOf(__bswap_32(x)) {
    _ = &x;
    return __bswap_32(x);
}
pub inline fn le32toh(x: anytype) @TypeOf(__uint32_identity(x)) {
    _ = &x;
    return __uint32_identity(x);
}
pub inline fn htobe64(x: anytype) @TypeOf(__bswap_64(x)) {
    _ = &x;
    return __bswap_64(x);
}
pub inline fn htole64(x: anytype) @TypeOf(__uint64_identity(x)) {
    _ = &x;
    return __uint64_identity(x);
}
pub inline fn be64toh(x: anytype) @TypeOf(__bswap_64(x)) {
    _ = &x;
    return __bswap_64(x);
}
pub inline fn le64toh(x: anytype) @TypeOf(__uint64_identity(x)) {
    _ = &x;
    return __uint64_identity(x);
}
pub const _SYS_SELECT_H = @as(c_int, 1);
pub const __FD_ZERO = @compileError("unable to translate macro: undefined identifier `__i`"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/bits/select.h:25:9
pub const __FD_SET = @compileError("unable to translate C expr: expected ')' instead got '|='"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/bits/select.h:32:9
pub const __FD_CLR = @compileError("unable to translate C expr: expected ')' instead got '&='"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/bits/select.h:34:9
pub inline fn __FD_ISSET(d: anytype, s: anytype) @TypeOf((__FDS_BITS(s)[@as(usize, @intCast(__FD_ELT(d)))] & __FD_MASK(d)) != @as(c_int, 0)) {
    _ = &d;
    _ = &s;
    return (__FDS_BITS(s)[@as(usize, @intCast(__FD_ELT(d)))] & __FD_MASK(d)) != @as(c_int, 0);
}
pub const __sigset_t_defined = @as(c_int, 1);
pub const ____sigset_t_defined = "";
pub const _SIGSET_NWORDS = __helpers.div(@as(c_int, 1024), @as(c_int, 8) * __helpers.sizeof(c_ulong));
pub const __timeval_defined = @as(c_int, 1);
pub const _STRUCT_TIMESPEC = @as(c_int, 1);
pub const __suseconds_t_defined = "";
pub const __NFDBITS = @as(c_int, 8) * __helpers.cast(c_int, __helpers.sizeof(__fd_mask));
pub inline fn __FD_ELT(d: anytype) @TypeOf(__helpers.div(d, __NFDBITS)) {
    _ = &d;
    return __helpers.div(d, __NFDBITS);
}
pub inline fn __FD_MASK(d: anytype) __fd_mask {
    _ = &d;
    return __helpers.cast(__fd_mask, @as(c_ulong, 1) << __helpers.rem(d, __NFDBITS));
}
pub inline fn __FDS_BITS(set: anytype) @TypeOf(set.*.__fds_bits) {
    _ = &set;
    return set.*.__fds_bits;
}
pub const FD_SETSIZE = __FD_SETSIZE;
pub const NFDBITS = __NFDBITS;
pub inline fn FD_SET(fd: anytype, fdsetp: anytype) @TypeOf(__FD_SET(fd, fdsetp)) {
    _ = &fd;
    _ = &fdsetp;
    return __FD_SET(fd, fdsetp);
}
pub inline fn FD_CLR(fd: anytype, fdsetp: anytype) @TypeOf(__FD_CLR(fd, fdsetp)) {
    _ = &fd;
    _ = &fdsetp;
    return __FD_CLR(fd, fdsetp);
}
pub inline fn FD_ISSET(fd: anytype, fdsetp: anytype) @TypeOf(__FD_ISSET(fd, fdsetp)) {
    _ = &fd;
    _ = &fdsetp;
    return __FD_ISSET(fd, fdsetp);
}
pub inline fn FD_ZERO(fdsetp: anytype) @TypeOf(__FD_ZERO(fdsetp)) {
    _ = &fdsetp;
    return __FD_ZERO(fdsetp);
}
pub const __blksize_t_defined = "";
pub const __blkcnt_t_defined = "";
pub const __fsblkcnt_t_defined = "";
pub const __fsfilcnt_t_defined = "";
pub const _BITS_PTHREADTYPES_COMMON_H = @as(c_int, 1);
pub const _THREAD_SHARED_TYPES_H = @as(c_int, 1);
pub const _BITS_PTHREADTYPES_ARCH_H = @as(c_int, 1);
pub const __SIZEOF_PTHREAD_MUTEX_T = @as(c_int, 40);
pub const __SIZEOF_PTHREAD_ATTR_T = @as(c_int, 56);
pub const __SIZEOF_PTHREAD_RWLOCK_T = @as(c_int, 56);
pub const __SIZEOF_PTHREAD_BARRIER_T = @as(c_int, 32);
pub const __SIZEOF_PTHREAD_MUTEXATTR_T = @as(c_int, 4);
pub const __SIZEOF_PTHREAD_COND_T = @as(c_int, 48);
pub const __SIZEOF_PTHREAD_CONDATTR_T = @as(c_int, 4);
pub const __SIZEOF_PTHREAD_RWLOCKATTR_T = @as(c_int, 8);
pub const __SIZEOF_PTHREAD_BARRIERATTR_T = @as(c_int, 4);
pub const __LOCK_ALIGNMENT = "";
pub const __ONCE_ALIGNMENT = "";
pub const _BITS_ATOMIC_WIDE_COUNTER_H = "";
pub const _THREAD_MUTEX_INTERNAL_H = @as(c_int, 1);
pub const __PTHREAD_MUTEX_HAVE_PREV = @as(c_int, 1);
pub const __PTHREAD_MUTEX_INITIALIZER = @compileError("unable to translate C expr: unexpected token '{'"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/x86-linux-gnu/bits/struct_mutex.h:55:10
pub const _RWLOCK_INTERNAL_H = "";
pub inline fn __PTHREAD_RWLOCK_INITIALIZER(__flags: anytype) @TypeOf(__flags) {
    _ = &__flags;
    return blk: {
        _ = @as(c_int, 0);
        _ = @as(c_int, 0);
        _ = @as(c_int, 0);
        _ = @as(c_int, 0);
        _ = @as(c_int, 0);
        _ = @as(c_int, 0);
        _ = @as(c_int, 0);
        _ = @as(c_int, 0);
        _ = @as(c_int, 0);
        _ = @as(c_int, 0);
        break :blk __flags;
    };
}
pub const __ONCE_FLAG_INIT = @compileError("unable to translate C expr: unexpected token '{'"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/libc/include/generic-glibc/bits/thread-shared-types.h:114:9
pub const __have_pthread_attr_t = @as(c_int, 1);
pub const _ALLOCA_H = @as(c_int, 1);
pub const __COMPAR_FN_T = "";
pub const _LIBCPP_STDLIB_H = "";
pub const @"bool" = bool;
pub const @"true" = @as(c_int, 1);
pub const @"false" = @as(c_int, 0);
pub const __bool_true_false_are_defined = @as(c_int, 1);
pub const __CLANG_STDINT_H = "";
pub const _STDINT_H = @as(c_int, 1);
pub const __GLIBC_USE_LIB_EXT2 = @as(c_int, 0);
pub const __GLIBC_USE_IEC_60559_BFP_EXT = @as(c_int, 0);
pub const __GLIBC_USE_IEC_60559_BFP_EXT_C23 = @as(c_int, 0);
pub const __GLIBC_USE_IEC_60559_EXT = @as(c_int, 0);
pub const __GLIBC_USE_IEC_60559_FUNCS_EXT = @as(c_int, 0);
pub const __GLIBC_USE_IEC_60559_FUNCS_EXT_C23 = @as(c_int, 0);
pub const __GLIBC_USE_IEC_60559_TYPES_EXT = @as(c_int, 0);
pub const _BITS_WCHAR_H = @as(c_int, 1);
pub const __WCHAR_MAX = __WCHAR_MAX__;
pub const __WCHAR_MIN = -__WCHAR_MAX - @as(c_int, 1);
pub const _BITS_STDINT_UINTN_H = @as(c_int, 1);
pub const _BITS_STDINT_LEAST_H = @as(c_int, 1);
pub const __intptr_t_defined = "";
pub const __INT64_C = __helpers.L_SUFFIX;
pub const __UINT64_C = __helpers.UL_SUFFIX;
pub const INT8_MIN = -@as(c_int, 128);
pub const INT16_MIN = -@as(c_int, 32767) - @as(c_int, 1);
pub const INT32_MIN = -__helpers.promoteIntLiteral(c_int, 2147483647, .decimal) - @as(c_int, 1);
pub const INT64_MIN = -__INT64_C(__helpers.promoteIntLiteral(c_int, 9223372036854775807, .decimal)) - @as(c_int, 1);
pub const INT8_MAX = @as(c_int, 127);
pub const INT16_MAX = @as(c_int, 32767);
pub const INT32_MAX = __helpers.promoteIntLiteral(c_int, 2147483647, .decimal);
pub const INT64_MAX = __INT64_C(__helpers.promoteIntLiteral(c_int, 9223372036854775807, .decimal));
pub const UINT8_MAX = @as(c_int, 255);
pub const UINT16_MAX = __helpers.promoteIntLiteral(c_int, 65535, .decimal);
pub const UINT32_MAX = __helpers.promoteIntLiteral(c_uint, 4294967295, .decimal);
pub const UINT64_MAX = __UINT64_C(__helpers.promoteIntLiteral(c_int, 18446744073709551615, .decimal));
pub const INT_LEAST8_MIN = -@as(c_int, 128);
pub const INT_LEAST16_MIN = -@as(c_int, 32767) - @as(c_int, 1);
pub const INT_LEAST32_MIN = -__helpers.promoteIntLiteral(c_int, 2147483647, .decimal) - @as(c_int, 1);
pub const INT_LEAST64_MIN = -__INT64_C(__helpers.promoteIntLiteral(c_int, 9223372036854775807, .decimal)) - @as(c_int, 1);
pub const INT_LEAST8_MAX = @as(c_int, 127);
pub const INT_LEAST16_MAX = @as(c_int, 32767);
pub const INT_LEAST32_MAX = __helpers.promoteIntLiteral(c_int, 2147483647, .decimal);
pub const INT_LEAST64_MAX = __INT64_C(__helpers.promoteIntLiteral(c_int, 9223372036854775807, .decimal));
pub const UINT_LEAST8_MAX = @as(c_int, 255);
pub const UINT_LEAST16_MAX = __helpers.promoteIntLiteral(c_int, 65535, .decimal);
pub const UINT_LEAST32_MAX = __helpers.promoteIntLiteral(c_uint, 4294967295, .decimal);
pub const UINT_LEAST64_MAX = __UINT64_C(__helpers.promoteIntLiteral(c_int, 18446744073709551615, .decimal));
pub const INT_FAST8_MIN = -@as(c_int, 128);
pub const INT_FAST16_MIN = -__helpers.promoteIntLiteral(c_long, 9223372036854775807, .decimal) - @as(c_int, 1);
pub const INT_FAST32_MIN = -__helpers.promoteIntLiteral(c_long, 9223372036854775807, .decimal) - @as(c_int, 1);
pub const INT_FAST64_MIN = -__INT64_C(__helpers.promoteIntLiteral(c_int, 9223372036854775807, .decimal)) - @as(c_int, 1);
pub const INT_FAST8_MAX = @as(c_int, 127);
pub const INT_FAST16_MAX = __helpers.promoteIntLiteral(c_long, 9223372036854775807, .decimal);
pub const INT_FAST32_MAX = __helpers.promoteIntLiteral(c_long, 9223372036854775807, .decimal);
pub const INT_FAST64_MAX = __INT64_C(__helpers.promoteIntLiteral(c_int, 9223372036854775807, .decimal));
pub const UINT_FAST8_MAX = @as(c_int, 255);
pub const UINT_FAST16_MAX = __helpers.promoteIntLiteral(c_ulong, 18446744073709551615, .decimal);
pub const UINT_FAST32_MAX = __helpers.promoteIntLiteral(c_ulong, 18446744073709551615, .decimal);
pub const UINT_FAST64_MAX = __UINT64_C(__helpers.promoteIntLiteral(c_int, 18446744073709551615, .decimal));
pub const INTPTR_MIN = -__helpers.promoteIntLiteral(c_long, 9223372036854775807, .decimal) - @as(c_int, 1);
pub const INTPTR_MAX = __helpers.promoteIntLiteral(c_long, 9223372036854775807, .decimal);
pub const UINTPTR_MAX = __helpers.promoteIntLiteral(c_ulong, 18446744073709551615, .decimal);
pub const INTMAX_MIN = -__INT64_C(__helpers.promoteIntLiteral(c_int, 9223372036854775807, .decimal)) - @as(c_int, 1);
pub const INTMAX_MAX = __INT64_C(__helpers.promoteIntLiteral(c_int, 9223372036854775807, .decimal));
pub const UINTMAX_MAX = __UINT64_C(__helpers.promoteIntLiteral(c_int, 18446744073709551615, .decimal));
pub const PTRDIFF_MIN = -__helpers.promoteIntLiteral(c_long, 9223372036854775807, .decimal) - @as(c_int, 1);
pub const PTRDIFF_MAX = __helpers.promoteIntLiteral(c_long, 9223372036854775807, .decimal);
pub const SIG_ATOMIC_MIN = -__helpers.promoteIntLiteral(c_int, 2147483647, .decimal) - @as(c_int, 1);
pub const SIG_ATOMIC_MAX = __helpers.promoteIntLiteral(c_int, 2147483647, .decimal);
pub const SIZE_MAX = __helpers.promoteIntLiteral(c_ulong, 18446744073709551615, .decimal);
pub const WCHAR_MIN = __WCHAR_MIN;
pub const WCHAR_MAX = __WCHAR_MAX;
pub const WINT_MIN = @as(c_uint, 0);
pub const WINT_MAX = __helpers.promoteIntLiteral(c_uint, 4294967295, .decimal);
pub inline fn INT8_C(c: anytype) @TypeOf(c) {
    _ = &c;
    return c;
}
pub inline fn INT16_C(c: anytype) @TypeOf(c) {
    _ = &c;
    return c;
}
pub inline fn INT32_C(c: anytype) @TypeOf(c) {
    _ = &c;
    return c;
}
pub const INT64_C = __helpers.L_SUFFIX;
pub inline fn UINT8_C(c: anytype) @TypeOf(c) {
    _ = &c;
    return c;
}
pub inline fn UINT16_C(c: anytype) @TypeOf(c) {
    _ = &c;
    return c;
}
pub const UINT32_C = __helpers.U_SUFFIX;
pub const UINT64_C = __helpers.UL_SUFFIX;
pub const INTMAX_C = __helpers.L_SUFFIX;
pub const UINTMAX_C = __helpers.UL_SUFFIX;
pub const alignas = @compileError("unable to translate C expr: unexpected token '_Alignas'"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/compiler/aro/include/stdalign.h:6:9
pub const alignof = @compileError("unable to translate C expr: expected '(' instead got ''"); // /home/delboni/Workspaces/zig/fabula/tools/zig-mach/lib/compiler/aro/include/stdalign.h:7:9
pub const __alignas_is_defined = @as(c_int, 1);
pub const __alignof_is_defined = @as(c_int, 1);
pub const FLT_RADIX = __FLT_RADIX__;
pub const FLT_MANT_DIG = __FLT_MANT_DIG__;
pub const DBL_MANT_DIG = __DBL_MANT_DIG__;
pub const LDBL_MANT_DIG = __LDBL_MANT_DIG__;
pub const FLT_EVAL_METHOD = __FLT_EVAL_METHOD__;
pub const DECIMAL_DIG = __DECIMAL_DIG__;
pub const FLT_DIG = __FLT_DIG__;
pub const DBL_DIG = __DBL_DIG__;
pub const LDBL_DIG = __LDBL_DIG__;
pub const FLT_MIN_EXP = __FLT_MIN_EXP__;
pub const DBL_MIN_EXP = __DBL_MIN_EXP__;
pub const LDBL_MIN_EXP = __LDBL_MIN_EXP__;
pub const FLT_MIN_10_EXP = __FLT_MIN_10_EXP__;
pub const DBL_MIN_10_EXP = __DBL_MIN_10_EXP__;
pub const LDBL_MIN_10_EXP = __LDBL_MIN_10_EXP__;
pub const FLT_MAX_EXP = __FLT_MAX_EXP__;
pub const DBL_MAX_EXP = __DBL_MAX_EXP__;
pub const LDBL_MAX_EXP = __LDBL_MAX_EXP__;
pub const FLT_MAX_10_EXP = __FLT_MAX_10_EXP__;
pub const DBL_MAX_10_EXP = __DBL_MAX_10_EXP__;
pub const LDBL_MAX_10_EXP = __LDBL_MAX_10_EXP__;
pub const FLT_MAX = __FLT_MAX__;
pub const DBL_MAX = __DBL_MAX__;
pub const LDBL_MAX = __LDBL_MAX__;
pub const FLT_EPSILON = __FLT_EPSILON__;
pub const DBL_EPSILON = __DBL_EPSILON__;
pub const LDBL_EPSILON = __LDBL_EPSILON__;
pub const FLT_MIN = __FLT_MIN__;
pub const DBL_MIN = __DBL_MIN__;
pub const LDBL_MIN = __LDBL_MIN__;
pub const FLT_TRUE_MIN = __FLT_DENORM_MIN__;
pub const DBL_TRUE_MIN = __DBL_DENORM_MIN__;
pub const LDBL_TRUE_MIN = __LDBL_DENORM_MIN__;
pub const FLT_DECIMAL_DIG = __FLT_DECIMAL_DIG__;
pub const DBL_DECIMAL_DIG = __DBL_DECIMAL_DIG__;
pub const LDBL_DECIMAL_DIG = __LDBL_DECIMAL_DIG__;
pub const FLT_HAS_SUBNORM = "";
pub const DBL_HAS_SUBNORM = "";
pub const LDBL_HAS_SUBNORM = "";
pub const JPC_API = "";
pub const JPC_ENABLE_ASSERTS = @as(c_int, 1);
pub const JPC_DOUBLE_PRECISION = @as(c_int, 0);
pub const JPC_RVEC_ALIGN = alignas(@as(c_int, 16));
pub const JPC_DEBUG_RENDERER = @as(c_int, 0);
pub const _JPC_REFTARGET_HEADER = @compileError("unable to translate macro: undefined identifier `__vfptr_header`"); // /home/delboni/Workspaces/zig/fabula/vendor/zjolt/libs/JoltC/JoltPhysicsC.h:45:9
pub const _JPC_VTABLE_HEADER = @compileError("unable to translate macro: undefined identifier `__vtable_header`"); // /home/delboni/Workspaces/zig/fabula/vendor/zjolt/libs/JoltC/JoltPhysicsC.h:53:9
pub const _JPC_REFTARGET_HEADER_ALIGN_16 = _JPC_REFTARGET_HEADER;
pub const JPC_PI = @as(f32, 3.14159265358979323846);
pub const JPC_COLLISION_GROUP_INVALID_GROUP = __helpers.promoteIntLiteral(c_int, 0xffffffff, .hex);
pub const JPC_COLLISION_GROUP_INVALID_SUB_GROUP = __helpers.promoteIntLiteral(c_int, 0xffffffff, .hex);
pub const JPC_BODY_ID_INVALID = __helpers.promoteIntLiteral(c_int, 0xffffffff, .hex);
pub const JPC_BODY_ID_INDEX_BITS = __helpers.promoteIntLiteral(c_int, 0x007fffff, .hex);
pub const JPC_BODY_ID_SEQUENCE_BITS = __helpers.promoteIntLiteral(c_int, 0x7F800000, .hex);
pub const JPC_BODY_ID_SEQUENCE_SHIFT = @as(c_int, 23);
pub const JPC_SUB_SHAPE_ID_EMPTY = __helpers.promoteIntLiteral(c_int, 0xffffffff, .hex);
pub const JPC_FLT_EPSILON = FLT_EPSILON;
pub inline fn JPC_ID_EQ(a: anytype, b: anytype) @TypeOf(a.id == b.id) {
    _ = &a;
    _ = &b;
    return a.id == b.id;
}
pub const _JPC_IS_FREED_BODY_BIT = @as(c_int, 0x1);
pub inline fn JPC_IS_VALID_BODY_POINTER(body_ptr: anytype) @TypeOf((__helpers.cast(usize, body_ptr) & _JPC_IS_FREED_BODY_BIT) == @as(c_int, 0)) {
    _ = &body_ptr;
    return (__helpers.cast(usize, body_ptr) & _JPC_IS_FREED_BODY_BIT) == @as(c_int, 0);
}
pub inline fn JPC_TRY_GET_BODY(all_body_ptrs: anytype, body_id: anytype) @TypeOf(if ((JPC_IS_VALID_BODY_POINTER(all_body_ptrs[@as(usize, @intCast(body_id.id & JPC_BODY_ID_INDEX_BITS))]) != 0) and (all_body_ptrs[@as(usize, @intCast(body_id.id & JPC_BODY_ID_INDEX_BITS))].*.id.id == body_id.id)) all_body_ptrs[@as(usize, @intCast(body_id.id & JPC_BODY_ID_INDEX_BITS))] else NULL) {
    _ = &all_body_ptrs;
    _ = &body_id;
    return if ((JPC_IS_VALID_BODY_POINTER(all_body_ptrs[@as(usize, @intCast(body_id.id & JPC_BODY_ID_INDEX_BITS))]) != 0) and (all_body_ptrs[@as(usize, @intCast(body_id.id & JPC_BODY_ID_INDEX_BITS))].*.id.id == body_id.id)) all_body_ptrs[@as(usize, @intCast(body_id.id & JPC_BODY_ID_INDEX_BITS))] else NULL;
}
pub const timeval = struct_timeval;
pub const timespec = struct_timespec;
pub const __pthread_internal_list = struct___pthread_internal_list;
pub const __pthread_internal_slist = struct___pthread_internal_slist;
pub const __pthread_mutex_s = struct___pthread_mutex_s;
pub const __pthread_rwlock_arch_t = struct___pthread_rwlock_arch_t;
pub const __pthread_cond_s = struct___pthread_cond_s;
pub const random_data = struct_random_data;
pub const drand48_data = struct_drand48_data;
pub const JPC_PhysicsStepListenerVTable = struct_JPC_PhysicsStepListenerVTable;
