    org #c000
    incbin "build/core.bin"
    dw toolsPacked
    inczx0 "build/payload.bin"
toolsPacked:
    inczx0 "build/tools.bin"
romUsedEnd:
    assert $ <= #10000
romFreeBytes equ #10000-romUsedEnd
    defs romFreeBytes,0
