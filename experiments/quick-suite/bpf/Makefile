# BPF programs and loader for the steer_policy_ops hook (MM-specs findings/21).
#   make objs KBUILD=/raid/ziy/build/linux-steer-bpf   # on the host: vmlinux.h from the build's BTF, then clang -target bpf
#   make loader                                        # in the guest (gcc + libbpf-dev): build/steer_load
# Objects are arch-neutral BPF bytecode with CO-RE relocations; vmlinux.h must come from the kernel they will run on.
KBUILD ?= /raid/ziy/build/linux-steer-bpf
CLANG ?= clang
BPFTOOL ?= bpftool
B = build
OBJS = $(B)/steer_policy.bpf.o $(B)/steer_alt.bpf.o

objs: $(OBJS)

# not a make dependency on $(KBUILD)/vmlinux: a missing vmlinux must not trigger make's built-in link rule
$(B)/vmlinux.h:
	mkdir -p $(B)
	test -f $(KBUILD)/vmlinux || { echo "no $(KBUILD)/vmlinux: build the kernel first"; exit 1; }
	$(BPFTOOL) btf dump file $(KBUILD)/vmlinux format c > $@.tmp && mv $@.tmp $@

$(B)/%.bpf.o: %.bpf.c steer_policy_common.h $(B)/vmlinux.h
	$(CLANG) -O2 -g -target bpf -D__TARGET_ARCH_arm64 -I$(B) -Wall -Wno-missing-declarations -c $< -o $@

loader: $(B)/steer_load
$(B)/steer_load: steer_load.c
	mkdir -p $(B)
	gcc -O2 -Wall -o $@ $< -lbpf

clean:
	rm -f $(OBJS) $(B)/steer_load
.PHONY: objs loader clean
