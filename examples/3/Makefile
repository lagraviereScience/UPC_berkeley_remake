# Example 3: locks, split-phase barrier and collectives.  See README.md.
#
# Standalone Makefile: it needs no other file.  It uses the Berkeley UPC
# toolchain built in this repository (compiler/install, which runs the
# translator in translator/install).  Paths are resolved from this file's
# location, so "make" works here, and "make -C <path to this dir>" works
# from anywhere.
#
# Targets:
#   all (default)  compile sync_collectives.upc into ./sync_collectives
#   run            run ./sync_collectives with THREADS UPC threads
#   check          run and compare the sorted output with expected-$(THREADS).txt
#   verbose        show the translator that upcc runs (the local TUPC)
#   clean          remove the binary and generated files
#
# Overridable variables (command line or environment):
#   BUPC_PREFIX  Berkeley UPC install prefix (default: <repo>/compiler/install)
#   UPCC         UPC compiler driver         (default: $(BUPC_PREFIX)/bin/upcc)
#   UPCRUN       UPC job launcher            (default: $(BUPC_PREFIX)/bin/upcrun)
#   THREADS      number of UPC threads for run/check (default: 4)
#   NETWORK      GASNet conduit (default: smp, the only one built here)
#   UPCFLAGS     extra flags for upcc (default: -O)
#   RUNFLAGS     extra flags for upcrun (default: -q, no startup banner)

PROG := sync_collectives

EXAMPLE_DIR  := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
REPO_ROOT    ?= $(abspath $(EXAMPLE_DIR)/../..)
BUPC_PREFIX  ?= $(REPO_ROOT)/compiler/install
UPCC         ?= $(BUPC_PREFIX)/bin/upcc
UPCRUN       ?= $(BUPC_PREFIX)/bin/upcrun
NETWORK      ?= smp
THREADS      ?= 4
UPCFLAGS     ?= -O
RUNFLAGS     ?= -q

SRC := $(PROG).upc

.PHONY: all run check verbose clean

all: $(PROG)

# Compile with the local toolchain.  upcc output is kept in $(PROG).build.log
# and any warning from the translator or the backend C compiler fails the build.
$(PROG): $(SRC)
	@test -x "$(UPCC)" || { echo "error: $(UPCC) not found; build compiler/ first (see README.md)" >&2; exit 1; }
	$(UPCC) -network=$(NETWORK) $(UPCFLAGS) -o $@ $< > $@.build.log 2>&1 || { cat $@.build.log >&2; exit 1; }
	@cat $@.build.log
	@if grep -qi 'warning' $@.build.log; then echo "error: upcc reported warnings (see $@.build.log)" >&2; exit 1; fi

run: $(PROG)
	$(UPCRUN) $(RUNFLAGS) -n $(THREADS) ./$(PROG)

# Run and compare the (sorted) output with expected-$(THREADS).txt.
check: $(PROG)
	$(UPCRUN) $(RUNFLAGS) -n $(THREADS) ./$(PROG) | LC_ALL=C sort > output-$(THREADS).txt
	LC_ALL=C sort expected-$(THREADS).txt | diff -u - output-$(THREADS).txt
	@echo "$(PROG): output OK with $(THREADS) threads"

# Show the translator that upcc runs (proves the local TUPC is used).
verbose: $(SRC)
	$(UPCC) -v -network=$(NETWORK) $(UPCFLAGS) -o $(PROG) $< 2>&1 | grep -E 'Translator location|translator/install/targ/(driver.nue/sgiupc|whirl2c/whirl2c)' | sed 's/^/  /'

clean:
	rm -rf $(PROG) $(PROG).build.log output-*.txt $(PROG)_pthread-link
