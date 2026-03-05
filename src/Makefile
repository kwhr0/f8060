PROGRAM = term

CFLAGS = -Wno-multichar

all: a.out

a.out: $(PROGRAM).asm cnv
	asl -w -L $(PROGRAM).asm
	p2hex $(PROGRAM).p
	./cnv $(PROGRAM).hex

clean:
	rm -f a.out *.{hex,lst,p}
