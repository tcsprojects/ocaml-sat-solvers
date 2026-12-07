# Builds a self-contained IPASIR shared library for CryptoMiniSat 5:
#   git clone https://github.com/msoos/cryptominisat.git
#   cd cryptominisat && mkdir build-static && cd build-static
#   cmake -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF \
#         -DCMAKE_POSITION_INDEPENDENT_CODE=ON -DNOZLIB=ON ..
#   cmake --build . --target cryptominisat5
#   make -C <this directory> CMS_SRC=/path/to/cryptominisat GMP_PREFIX=/opt/local
# (CryptoMiniSat needs GMP, e.g. MacPorts' gmp under /opt/local.)
CMS_SRC ?= ../../../cryptominisat
CMS_BUILD ?= $(CMS_SRC)/build-static
GMP_PREFIX ?= /usr/local
CXX ?= c++
UNAME := $(shell uname -s)
ifeq ($(UNAME),Darwin)
  LIB = libipasircryptominisat.dylib
  SHARED = -dynamiclib
else
  LIB = libipasircryptominisat.so
  SHARED = -shared
endif

STATIC_LIBS = $(CMS_BUILD)/lib/libcryptominisat5.a \
  $(CMS_BUILD)/_deps/cadiback-build/libcadiback.a \
  $(CMS_BUILD)/_deps/cadical-build/libcadical.a

$(LIB): ipasir_cryptominisat.cc $(STATIC_LIBS)
	$(CXX) -std=c++17 -O2 -fPIC $(SHARED) -I$(CMS_SRC)/src -I$(GMP_PREFIX)/include \
	  -o $@ $< $(STATIC_LIBS) -L$(GMP_PREFIX)/lib -lgmpxx -lgmp -lpthread

clean:
	rm -f libipasircryptominisat.so libipasircryptominisat.dylib

.PHONY: clean
