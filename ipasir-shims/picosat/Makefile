# Builds an IPASIR shared library on top of an installed PicoSAT.
#   make PICOSAT_PREFIX=/opt/local      (MacPorts)
#   make PICOSAT_PREFIX=/usr/local      (built from source)
PICOSAT_PREFIX ?= /usr/local
CC ?= cc
UNAME := $(shell uname -s)
ifeq ($(UNAME),Darwin)
  LIB = libipasirpicosat.dylib
  SHARED = -dynamiclib
else
  LIB = libipasirpicosat.so
  SHARED = -shared
endif

$(LIB): ipasir_picosat.c
	$(CC) -std=c99 -O2 -fPIC $(SHARED) -I$(PICOSAT_PREFIX)/include \
	  -o $@ $< $(PICOSAT_PREFIX)/lib/libpicosat.a

clean:
	rm -f libipasirpicosat.so libipasirpicosat.dylib

.PHONY: clean
