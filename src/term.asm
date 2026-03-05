	  cpu sc/mp
	  org 0

; const

cr	=	13

; var offset

x	=	0
y	=	1
src	=	2	; 2bytes
tmp	=	4
yofs	=	5
srcend	=	6

l	function	v,v&0xff
h	function	v,v>>8

; use: ac
lea	macro	reg,ptr
	ldi	l(ptr)
	xpal	reg
	ldi	h(ptr)
	xpah	reg
	endm

; use: ac
call	macro	ptr
	lea	p3,ptr-1
	xppc	p3
	endm

ret	macro
	xppc	p3
	endm

; extended opcode

out_i2c_data	macro
	db	0x20
	endm

in_putc_data	macro
	db	0x21
	endm

out_src_chr	macro
	db	0x22
	endm

in_i2c_busy	macro
	db	0x23
	endm

; inline macro

i2c_byte	macro
	xae
$$loop:
	in_i2c_busy
	jnz	$$loop
	lde
	out_i2c_data
	endm

i2c_command	macro
	ldi	0
	cas
	ldi	0x78
	i2c_byte
	ldi	0x00
	i2c_byte
	endm

i2c_data	macro
	ldi	0
	cas
	ldi	0x78
	i2c_byte
	ldi	0x40
	i2c_byte
	endm

i2c_stop	macro
	ldi	1
	cas
	ldi	0xff
	i2c_byte
	endm

; start
	nop
	lea	p1,0x7f0	; work pointer
	ldi	0
	st	srcend(p1)
	lea	p2,initdata
	ldi	32
	st	tmp(p1)
	i2c_command
init_loop:
	ld	@1(p2)
	i2c_byte
	dld	tmp(p1)
	jnz	init_loop
	i2c_stop
	ldi	l(basic)
	st	src(p1)
	ldi	h(basic)
	st	src+1(p1)
main_loop:
	csa
	ani	0x20	; putc valid
	jz	l1
	call	putc
l1:
	ld	srcend(p1)
	jnz	main_loop
	csa
	ani	0x10	; getc valid
	jnz	main_loop
	ld	src(p1)
	xpal	p2
	ld	src+1(p1)
	xpah	p2
	ld	@1(p2)
	jnz	l2
	ldi	1
	st	srcend(p1)
	call	cls
	jmp	main_loop
l2:
	out_src_chr
	xpal	p2
	st	src(p1)
	xpah	p2
	st	src+1(p1)
	jmp	main_loop

; in: a=code
putc:
	in_putc_data
	xae
	lde
	scl
	cai	cr
	jz	putc_cr
	lde
	ani	0x7f
	scl
	cai	' '
	xae
	lde
	ccl
	ade
	ade
	xae	; l(x3)
	ldi	0
	adi	0
	st	tmp(p1)	; h(x3)
	lde
	ade
	xae	; l(x6)
	ld	tmp(p1)
	add	tmp(p1)
	st	tmp(p1)	; h(x6)
	lde
	adi	l(font)
	xpal	p2
	ld	tmp(p1)
	adi	h(font)
	xpah	p2
	ldi	6
	st	tmp(p1)
	i2c_data
putc1:
	ld	@1(p2)
	i2c_byte
	dld	tmp(p1)
	jnz	putc1
	i2c_stop
	ild	x(p1)
	scl
	cai	20	; character/line
	jz	putc_cr
	ret
putc_cr:
	i2c_command
	ldi	0
	i2c_byte
	ldi	0x10
	i2c_byte
	ild	y(p1)
	ani	7
	ori	0xb0
	i2c_byte
	i2c_stop
	; clear line
	ldi	128
	st	tmp(p1)
	i2c_data
putc2:
	ldi	0
	i2c_byte
	dld	tmp(p1)
	jnz	putc2
	i2c_stop
	;
	ldi	0
	st	x(p1)
	ld	yofs(p1)
	ccl
	adi	8
	st	yofs(p1)
	;
	i2c_command
	ldi	0
	i2c_byte
	ldi	0x10
	i2c_byte
	ld	y(p1)
	ani	7
	ori	0xb0
	i2c_byte
	ldi	0xd3
	i2c_byte
	ld	yofs(p1)
	i2c_byte
	i2c_stop
	ret

cls:
	ldi	0
	st	x(p1)
	ldi	0xfc
	st	y(p1)
	i2c_data
cls_loop:
	ldi	0
	i2c_byte
	ild	x(p1)
	jnz	cls_loop
	ild	y(p1)
	jnz	cls_loop
	i2c_stop
	ldi	0
	st	yofs(p1)
	ldi	7
	st	y(p1)	; start from bottom
	i2c_command
	ldi	0
	i2c_byte
	ldi	0x10
	i2c_byte
	ldi	0xb7
	i2c_byte
	i2c_stop
	ret

basic:
	db	"1 PRINT I;:I=I+1:GOTO 1",cr
	db	"RUN",cr
	db	0

	include ssd1306xled.inc
