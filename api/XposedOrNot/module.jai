// XposedOrNot: a client for the XposedOrNot breach API, ported from the npm package
// `xposedornot` 0.2.0 (https://github.com/XposedOrNot/XposedOrNot-JS).
//
//     xon: XposedOrNot;                       // a zeroed client uses the free API
//     result, error := check_email(*xon, "test@example.com");
//     if error.kind != .NONE { print("%\n", error_text(error)); return; }
//     defer free_result(*result);
//
// Results come from context.allocator and are yours: release them with `free_result`.
// The strings of a `Xon_Error` are in temporary storage.
// A client is not thread-safe. Inside `Io.io_run`, waiting blocks only the calling fiber.

#import "Basic";
#import "String";
#import "Extensions/Json";
Http :: #import "Extensions/Http";
Io :: #import "Extensions/Io";

#load "errors.jai";
#load "types.jai";
#load "validation.jai";
#load "request.jai";
#load "endpoints.jai";
#load "keccak.jai";
