# Builds an IPASIR shared library on top of an installed Z3.
#   make Z3_PREFIX=/opt/local      (MacPorts: port install z3)
#   make Z3_PREFIX=/opt/homebrew   (Homebrew on Apple silicon)
#   make Z3_PREFIX=/usr            (Debian/Ubuntu: apt install libz3-dev)
# The library links to Z3's shared library, which must stay installed.
Z3_PREFIX ?= /usr/local
CC ?= cc
UNAME := $(shell uname -s)
ifeq ($(UNAME),Darwin)
  LIB = libipasirz3.dylib
  SHARED = -dynamiclib
  Z3LIB = $(Z3_PREFIX)/lib/libz3.dylib -Wl,-rpath,$(Z3_PREFIX)/lib
else
  LIB = libipasirz3.so
  SHARED = -shared
  Z3LIB = -L$(Z3_PREFIX)/lib -Wl,-rpath,$(Z3_PREFIX)/lib -lz3
endif

$(LIB): ipasir_z3.c
	$(CC) -std=c99 -D_POSIX_C_SOURCE=200809L -O2 -fPIC $(SHARED) -I$(Z3_PREFIX)/include \
	  -o $@ $< $(Z3LIB) -lpthread

clean:
	rm -f libipasirz3.so libipasirz3.dylib

.PHONY: clean
