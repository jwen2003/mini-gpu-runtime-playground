Disassembly of section .text:

0000000000000000 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)>:
   0:	endbr64
   4:	test   rcx,rcx
   7:	je     25b <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x25b>
   d:	test   r8,r8
  10:	je     25b <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x25b>
  16:	push   r15
  18:	mov    rax,r8
  1b:	push   r14
  1d:	mov    r14,rdx
  20:	push   r13
  22:	push   r12
  24:	mov    r12,rdi
  27:	push   rbp
  28:	mov    rbp,rsi
  2b:	push   rbx
  2c:	sub    rsp,0x48
  30:	mov    QWORD PTR [rsp+0x20],rcx
  35:	test   rdx,rdx
  38:	je     3e <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x3e>
			3a: R_X86_64_PC32	.text.unlikely+0x2e
  3e:	test   r9,r9
  41:	je     203 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x203>
  47:	test   rdi,rdi
  4a:	je     50 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x50>
			4c: R_X86_64_PC32	.text.unlikely-0x4
  50:	test   rsi,rsi
  53:	je     59 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x59>
			55: R_X86_64_PC32	.text.unlikely-0x4
  59:	mov    rdx,r9
  5c:	mov    QWORD PTR [rsp],rdi
  60:	mov    rsi,r8
  63:	lea    rcx,[r8+r8*2]
  67:	shr    rdx,0x2
  6b:	mov    QWORD PTR [rsp+0x38],r14
  70:	shl    rsi,0x4
  74:	xor    r10d,r10d
  77:	shl    rdx,0x4
  7b:	lea    rbx,[r9*4+0x0]
  83:	shl    rcx,0x2
  87:	xor    r13d,r13d
  8a:	mov    QWORD PTR [rsp+0x30],rdx
  8f:	mov    QWORD PTR [rsp+0x28],rbx
  94:	lea    rbx,[r9-0x1]
  98:	mov    QWORD PTR [rsp+0x8],rbx
  9d:	xor    ebx,ebx
  9f:	nop
  a0:	mov    rdx,QWORD PTR [rsp+0x38]
  a5:	mov    QWORD PTR [rsp+0x10],r13
  aa:	mov    r11,rbp
  ad:	xor    r8d,r8d
  b0:	mov    QWORD PTR [rsp+0x18],r10
  b5:	lea    r15,[rdx+r10*4]
  b9:	mov    rdx,QWORD PTR [rsp+0x30]
  be:	add    rdx,QWORD PTR [rsp]
  c2:	nop    DWORD PTR [rax]
  c5:	data16 cs nop WORD PTR [rax+rax*1+0x0]
  d0:	cmp    QWORD PTR [rsp+0x8],0x2
  d6:	jbe    250 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x250>
  dc:	mov    r10,QWORD PTR [rsp]
  e0:	mov    rdi,r11
  e3:	pxor   xmm1,xmm1
  e7:	nop    WORD PTR [rax+rax*1+0x0]
  f0:	movss  xmm0,DWORD PTR [rdi+rcx*1]
  f5:	movss  xmm2,DWORD PTR [rdi+rax*8]
  fa:	add    r10,0x10
  fe:	movss  xmm3,DWORD PTR [rdi+rax*4]
 103:	movups xmm4,XMMWORD PTR [r10-0x10]
 108:	unpcklps xmm2,xmm0
 10b:	movss  xmm0,DWORD PTR [rdi]
 10f:	add    rdi,rsi
 112:	unpcklps xmm0,xmm3
 115:	movlhps xmm0,xmm2
 118:	mulps  xmm0,xmm4
 11b:	addss  xmm1,xmm0
 11f:	movaps xmm2,xmm0
 122:	shufps xmm2,xmm0,0x55
 126:	addss  xmm2,xmm1
 12a:	movaps xmm1,xmm0
 12d:	unpckhps xmm1,xmm0
 130:	shufps xmm0,xmm0,0xff
 134:	addss  xmm1,xmm2
 138:	addss  xmm1,xmm0
 13c:	cmp    r10,rdx
 13f:	jne    f0 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xf0>
 141:	test   r9b,0x3
 145:	je     230 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x230>
 14b:	mov    rdi,r9
 14e:	and    rdi,0xfffffffffffffffc
 152:	mov    r10,rax
 155:	lea    r14,[rdi+rbx*1]
 159:	imul   r10,rdi
 15d:	movss  xmm0,DWORD PTR [r12+r14*4]
 163:	lea    r13,[r10+r8*1]
 167:	mulss  xmm0,DWORD PTR [rbp+r13*4+0x0]
 16e:	lea    r13,[rdi+0x1]
 172:	addss  xmm0,xmm1
 176:	cmp    r13,r9
 179:	jae    1b5 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1b5>
 17b:	add    r10,rax
 17e:	add    r13,rbx
 181:	add    rdi,0x2
 185:	add    r10,r8
 188:	movss  xmm1,DWORD PTR [r12+r13*4]
 18e:	mulss  xmm1,DWORD PTR [rbp+r10*4+0x0]
 195:	addss  xmm0,xmm1
 199:	cmp    rdi,r9
 19c:	jae    1b5 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1b5>
 19e:	add    r10,rax
 1a1:	add    rdi,rbx
 1a4:	movss  xmm1,DWORD PTR [rbp+r10*4+0x0]
 1ab:	mulss  xmm1,DWORD PTR [r12+rdi*4]
 1b1:	addss  xmm0,xmm1
 1b5:	movss  DWORD PTR [r15+r8*4],xmm0
 1bb:	add    r8,0x1
 1bf:	add    r11,0x4
 1c3:	cmp    r8,rax
 1c6:	jb     d0 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xd0>
 1cc:	mov    r13,QWORD PTR [rsp+0x10]
 1d1:	mov    r10,QWORD PTR [rsp+0x18]
 1d6:	add    rbx,r9
 1d9:	mov    rdi,QWORD PTR [rsp+0x28]
 1de:	add    QWORD PTR [rsp],rdi
 1e2:	add    r13,0x1
 1e6:	add    r10,rax
 1e9:	cmp    r13,QWORD PTR [rsp+0x20]
 1ee:	jb     a0 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xa0>
 1f4:	add    rsp,0x48
 1f8:	pop    rbx
 1f9:	pop    rbp
 1fa:	pop    r12
 1fc:	pop    r13
 1fe:	pop    r14
 200:	pop    r15
 202:	ret
 203:	mov    rbx,rcx
 206:	imul   rbx,r8
 20a:	mov    rax,rbx
 20d:	shl    rax,0x2
 211:	mov    rdx,rax
 214:	je     1f4 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1f4>
 216:	add    rsp,0x48
 21a:	mov    rdi,r14
 21d:	xor    esi,esi
 21f:	pop    rbx
 220:	pop    rbp
 221:	pop    r12
 223:	pop    r13
 225:	pop    r14
 227:	pop    r15
 229:	jmp    22e <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x22e>
			22a: R_X86_64_PLT32	memset-0x4
 22e:	xchg   ax,ax
 230:	movss  DWORD PTR [r15+r8*4],xmm1
 236:	add    r8,0x1
 23a:	add    r11,0x4
 23e:	cmp    r8,rax
 241:	jb     dc <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xdc>
 247:	jmp    1cc <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1cc>
 249:	nop    DWORD PTR [rax+0x0]
 250:	xor    edi,edi
 252:	pxor   xmm1,xmm1
 256:	jmp    152 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x152>
 25b:	ret

Disassembly of section .text.unlikely:

0000000000000000 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]>:
   0:	mov    edi,0x10
   5:	call   a <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0xa>
			6: R_X86_64_PLT32	__cxa_allocate_exception-0x4
   a:	lea    rsi,[rip+0x0]        # 11 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x11>
			d: R_X86_64_PC32	.LC2-0x4
  11:	mov    rdi,rax
  14:	mov    rbx,rax
  17:	call   1c <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x1c>
			18: R_X86_64_PLT32	std::invalid_argument::invalid_argument(char const*)-0x4
  1c:	mov    rdx,QWORD PTR [rip+0x0]        # 23 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x23>
			1f: R_X86_64_REX_GOTPCRELX	std::invalid_argument::~invalid_argument()-0x4
  23:	lea    rsi,[rip+0x0]        # 2a <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x2a>
			26: R_X86_64_PC32	typeinfo for std::invalid_argument-0x4
  2a:	mov    rdi,rbx
  2d:	call   32 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x32>
			2e: R_X86_64_PLT32	__cxa_throw-0x4
  32:	mov    edi,0x10
  37:	call   3c <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x3c>
			38: R_X86_64_PLT32	__cxa_allocate_exception-0x4
  3c:	lea    rsi,[rip+0x0]        # 43 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x43>
			3f: R_X86_64_PC32	.LC1-0x4
  43:	mov    rdi,rax
  46:	mov    rbx,rax
  49:	call   4e <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x4e>
			4a: R_X86_64_PLT32	std::invalid_argument::invalid_argument(char const*)-0x4
  4e:	mov    rdx,QWORD PTR [rip+0x0]        # 55 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x55>
			51: R_X86_64_REX_GOTPCRELX	std::invalid_argument::~invalid_argument()-0x4
  55:	lea    rsi,[rip+0x0]        # 5c <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x5c>
			58: R_X86_64_PC32	typeinfo for std::invalid_argument-0x4
  5c:	mov    rdi,rbx
  5f:	call   64 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x64>
			60: R_X86_64_PLT32	__cxa_throw-0x4
  64:	endbr64
  68:	mov    rbp,rax
  6b:	mov    rdi,rbx
  6e:	call   73 <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x73>
			6f: R_X86_64_PLT32	__cxa_free_exception-0x4
  73:	mov    rdi,rbp
  76:	call   7b <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x7b>
			77: R_X86_64_PLT32	_Unwind_Resume-0x4
  7b:	endbr64
  7f:	mov    rbp,rax
  82:	mov    rdi,rbx
  85:	call   8a <mini_gpu::matmul_cpu_ijk(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x8a>
			86: R_X86_64_PLT32	__cxa_free_exception-0x4
  8a:	mov    rdi,rbp
  8d:	call   92 <.LC2+0x52>
			8e: R_X86_64_PLT32	_Unwind_Resume-0x4
