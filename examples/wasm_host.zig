const catalog = @import("catalog.zig");

export fn fabula_run_example(name_ptr: [*]const u8, name_len: usize) c_int {
    return if (catalog.run(name_ptr[0..name_len])) 0 else 1;
}
