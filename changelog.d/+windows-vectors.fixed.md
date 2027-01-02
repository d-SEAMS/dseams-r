On Windows the engine stores its wide vectors with unaligned instructions. GCC aligns the stack to 16 bytes there, and the aligned instructions could end R.
