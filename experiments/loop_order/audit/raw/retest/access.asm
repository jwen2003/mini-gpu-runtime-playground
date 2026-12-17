0000000000001a00 <void walk<true>(float volatile*, unsigned long, unsigned long)>:
    1a00:	endbr64
    1a04:	test   rsi,rsi
    1a07:	je     1a36 <void walk<true>(float volatile*, unsigned long, unsigned long)+0x36>
    1a09:	cmp    rdx,0x1
    1a0d:	jne    1a40 <void walk<true>(float volatile*, unsigned long, unsigned long)+0x40>
    1a0f:	movss  xmm1,DWORD PTR [rip+0x5ed]        # 2004 <_IO_stdin_used+0x4>
    1a17:	lea    rax,[rdi+rsi*4]
    1a1b:	nop    DWORD PTR [rax+rax*1+0x0]
    1a20:	movss  xmm0,DWORD PTR [rdi]
    1a24:	add    rdi,0x4
    1a28:	addss  xmm0,xmm1
    1a2c:	movss  DWORD PTR [rdi-0x4],xmm0
    1a31:	cmp    rdi,rax
    1a34:	jne    1a20 <void walk<true>(float volatile*, unsigned long, unsigned long)+0x20>
    1a36:	ret
    1a37:	nop    WORD PTR [rax+rax*1+0x0]
    1a40:	movss  xmm1,DWORD PTR [rip+0x5bc]        # 2004 <_IO_stdin_used+0x4>
    1a48:	shl    rdx,0x2
    1a4c:	xor    eax,eax
    1a4e:	nop    DWORD PTR [rax+0x0]
    1a55:	data16 cs nop WORD PTR [rax+rax*1+0x0]
    1a60:	movss  xmm0,DWORD PTR [rdi]
    1a64:	add    rax,0x1
    1a68:	addss  xmm0,xmm1
    1a6c:	movss  DWORD PTR [rdi],xmm0
    1a70:	add    rdi,rdx
    1a73:	cmp    rsi,rax
    1a76:	jne    1a60 <void walk<true>(float volatile*, unsigned long, unsigned long)+0x60>
    1a78:	ret
    1a79:	nop    DWORD PTR [rax+0x0]

0000000000001a80 <void walk<false>(float volatile*, unsigned long, unsigned long)>:
    1a80:	endbr64
    1a84:	test   rsi,rsi
    1a87:	je     1ad2 <void walk<false>(float volatile*, unsigned long, unsigned long)+0x52>
    1a89:	cmp    rdx,0x1
    1a8d:	jne    1ad8 <void walk<false>(float volatile*, unsigned long, unsigned long)+0x58>
    1a8f:	lea    rax,[rdi+rsi*4]
    1a93:	and    esi,0x1
    1a96:	je     1ac0 <void walk<false>(float volatile*, unsigned long, unsigned long)+0x40>
    1a98:	movss  xmm0,DWORD PTR [rdi]
    1a9c:	add    rdi,0x4
    1aa0:	cmp    rdi,rax
    1aa3:	je     1af1 <void walk<false>(float volatile*, unsigned long, unsigned long)+0x71>
    1aa5:	nop    DWORD PTR [rax+rax*1+0x0]
    1aaa:	data16 cs nop WORD PTR [rax+rax*1+0x0]
    1ab5:	data16 cs nop WORD PTR [rax+rax*1+0x0]
    1ac0:	movss  xmm0,DWORD PTR [rdi]
    1ac4:	movss  xmm0,DWORD PTR [rdi+0x4]
    1ac9:	add    rdi,0x8
    1acd:	cmp    rdi,rax
    1ad0:	jne    1ac0 <void walk<false>(float volatile*, unsigned long, unsigned long)+0x40>
    1ad2:	ret
    1ad3:	nop    DWORD PTR [rax+rax*1+0x0]
    1ad8:	shl    rdx,0x2
    1adc:	xor    eax,eax
    1ade:	xchg   ax,ax
    1ae0:	add    rax,0x1
    1ae4:	movss  xmm0,DWORD PTR [rdi]
    1ae8:	add    rdi,rdx
    1aeb:	cmp    rsi,rax
    1aee:	jne    1ae0 <void walk<false>(float volatile*, unsigned long, unsigned long)+0x60>
    1af0:	ret
    1af1:	ret
    1af2:	cs nop WORD PTR [rax+rax*1+0x0]
    1afc:	nop    DWORD PTR [rax+0x0]
