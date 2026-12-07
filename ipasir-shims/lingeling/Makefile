# Builds an IPASIR shared library on top of Lingeling:
#   git clone https://github.com/arminbiere/lingeling.git
#   (cd lingeling && ./configure.sh && make liblgl.a)
#   make LINGELING_SRC=/path/to/lingeling
LINGELING_SRC ?= ../../../lingeling
CC ?= cc
UNAME := $(shell uname -s)
ifeq ($(UNAME),Darwin)
  LIB = libipasirlingeling.dylib
  SHARED = -dynamiclib
else
  LIB = libipasirlingeling.so
  SHARED = -shared
endif

$(LIB): ipasir_lingeling.c $(LINGELING_SRC)/liblgl.a
	$(CC) -std=c99 -O2 -fPIC $(SHARED) -I$(LINGELING_SRC) \
	  -o $@ $< $(LINGELING_SRC)/liblgl.a -lm

clean:
	rm -f libipasirlingeling.so libipasirlingeling.dylib

.PHONY: clean
