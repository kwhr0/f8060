#!/bin/sh

asl -cpu sc/mp -D EMULA -w -L nibl_19761217.asm &&
p2hex nibl_19761217 -r '$-$' &&
mv nibl_19761217.hex NIBL.hex &&
mv nibl_19761217.lst NIBL.lst &&
rm nibl_19761217.p
