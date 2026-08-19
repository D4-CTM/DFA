//! Collection of helper methods + data structures used 
//! through out the project
pub const fileReader = @import("fileReader.zig");
const verifier = @import("verifier.zig");

pub const VerifyDFA = verifier.verify;
