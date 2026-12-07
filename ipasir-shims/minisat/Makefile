# Builds an IPASIR shared library on top of an installed MiniSat 2.2.
#   make MINISAT_PREFIX=/opt/local      (MacPorts)
#   make MINISAT_PREFIX=/usr/local      (built from source)
MINISAT_PREFIX ?= /usr/local
CXX ?= c++
UNAME := $(shell uname -s)
ifeq ($(UNAME),Darwin)
  LIB = libipasirminisat.dylib
  SHARED = -dynamiclib
else
  LIB = libipasirminisat.so
  SHARED = -shared
endif

$(LIB): ipasir_minisat.cc
	$(CXX) -std=c++11 -O2 -fPIC $(SHARED) -I$(MINISAT_PREFIX)/include \
	  -D__STDC_LIMIT_MACROS -D__STDC_FORMAT_MACROS \
	  -o $@ $< $(MINISAT_PREFIX)/lib/libminisat.a

clean:
	rm -f libipasirminisat.so libipasirminisat.dylib

.PHONY: clean
