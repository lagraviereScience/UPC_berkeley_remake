# Build / run / check every numbered example with the local Berkeley UPC
# toolchain (compiler/install, translator/install).  Variables such as
# BUPC_PREFIX, UPCC, UPCRUN and THREADS are passed down to each example.
EXAMPLES := $(sort $(patsubst %/Makefile,%,$(wildcard [0-9]*/Makefile)))

.PHONY: all run check verbose clean $(EXAMPLES)

all check run verbose clean:
	@set -e; for d in $(EXAMPLES); do \
	  echo "=== examples/$$d: make $@"; \
	  $(MAKE) --no-print-directory -C $$d $@; \
	done
