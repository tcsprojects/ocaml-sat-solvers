# Builds an IPASIR shared library from the Glucose 4.2 sources:
#   git clone https://github.com/audemard/glucose.git
#   make GLUCOSE_SRC=/path/to/glucose
GLUCOSE_SRC ?= ../../../glucose
CXX ?= c++
UNAME := $(shell uname -s)
ifeq ($(UNAME),Darwin)
  LIB = libipasirglucose.dylib
  SHARED = -dynamiclib
else
  LIB = libipasirglucose.so
  SHARED = -shared
endif

SOURCES = ipasir_glucose.cc \
  $(GLUCOSE_SRC)/core/Solver.cc $(GLUCOSE_SRC)/core/lcm.cc \
  $(GLUCOSE_SRC)/simp/SimpSolver.cc \
  $(GLUCOSE_SRC)/utils/Options.cc $(GLUCOSE_SRC)/utils/System.cc

$(LIB): $(SOURCES)
	$(CXX) -std=c++11 -O3 -DNDEBUG -fPIC $(SHARED) -I$(GLUCOSE_SRC) \
	  -D__STDC_LIMIT_MACROS -D__STDC_FORMAT_MACROS -w \
	  -o $@ $(SOURCES)

clean:
	rm -f libipasirglucose.so libipasirglucose.dylib

.PHONY: clean
