Disassembly of section .text:

0000000000000000 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)>:
   0:	endbr64
   4:	test   rcx,rcx
   7:	je     2de <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x2de>
   d:	test   r8,r8
  10:	je     2de <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x2de>
  16:	push   r15
  18:	mov    r15,r9
  1b:	push   r14
  1d:	push   r13
  1f:	push   r12
  21:	mov    r12,rdx
  24:	push   rbp
  25:	push   rbx
  26:	sub    rsp,0x68
  2a:	mov    QWORD PTR [rsp+0x48],rcx
  2f:	mov    QWORD PTR [rsp+0x8],rsi
  34:	mov    QWORD PTR [rsp+0x40],rdi
  39:	test   rdx,rdx
  3c:	je     42 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x42>
			3e: R_X86_64_PC32	.text.unlikely+0x2e
  42:	test   r9,r9
  45:	je     291 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x291>
  4b:	cmp    QWORD PTR [rsp+0x40],0x0
  51:	je     57 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x57>
			53: R_X86_64_PC32	.text.unlikely-0x4
  57:	cmp    QWORD PTR [rsp+0x8],0x0
  5d:	je     63 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x63>
			5f: R_X86_64_PC32	.text.unlikely-0x4
  63:	mov    rdx,rcx
  66:	lea    rbx,[r8*4+0x0]
  6e:	imul   rdx,rbx
  72:	test   rdx,rdx
  75:	je     8b <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x8b>
  77:	xor    esi,esi
  79:	mov    rdi,r12
  7c:	mov    QWORD PTR [rsp+0x10],r8
  81:	call   86 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x86>
			82: R_X86_64_PLT32	memset-0x4
  86:	mov    r8,QWORD PTR [rsp+0x10]
  8b:	mov    rdi,QWORD PTR [rsp+0x40]
  90:	mov    rcx,r8
  93:	lea    r13,[r8-0x1]
  97:	xor    r11d,r11d
  9a:	mov    rdx,0xfffffffffffffffc
  a1:	shr    rcx,0x2
  a5:	xor    r14d,r14d
  a8:	xor    ebp,ebp
  aa:	lea    rax,[r15*4+0x0]
  b2:	sub    rdx,QWORD PTR [rsp+0x8]
  b7:	shl    rcx,0x4
  bb:	mov    QWORD PTR [rsp+0x50],rax
  c0:	add    rax,rdi
  c3:	mov    rdi,r8
  c6:	and    rdi,0xfffffffffffffffc
  ca:	mov    QWORD PTR [rsp+0x58],rdx
  cf:	mov    QWORD PTR [rsp+0x20],rdi
  d4:	mov    QWORD PTR [rsp+0x10],rax
  d9:	mov    rax,r12
  dc:	nop    DWORD PTR [rax+0x0]
  e0:	mov    rdi,QWORD PTR [rsp+0x40]
  e5:	mov    rsi,QWORD PTR [rsp+0x58]
  ea:	xor    r9d,r9d
  ed:	mov    rdx,QWORD PTR [rsp+0x8]
  f2:	lea    rdi,[rdi+r11*4]
  f6:	lea    r10,[rsi+rax*1]
  fa:	movss  xmm2,DWORD PTR [rdi]
  fe:	cmp    r8,0x1
 102:	je     211 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x211>
 108:	mov    QWORD PTR [rsp+0x28],rbp
 10d:	mov    QWORD PTR [rsp+0x30],r11
 112:	mov    QWORD PTR [rsp+0x38],r15
 117:	cmp    r10,0x8
 11b:	jbe    202 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x202>
 121:	cmp    r13,0x2
 125:	jbe    2d1 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x2d1>
 12b:	movaps xmm1,xmm2
 12e:	xor    esi,esi
 130:	shufps xmm1,xmm1,0x0
 134:	nop
 135:	data16 cs nop WORD PTR [rax+rax*1+0x0]
 140:	movups xmm0,XMMWORD PTR [rdx+rsi*1]
 144:	movups xmm3,XMMWORD PTR [rax+rsi*1]
 148:	mulps  xmm0,xmm1
 14b:	addps  xmm0,xmm3
 14e:	movups XMMWORD PTR [rax+rsi*1],xmm0
 152:	add    rsi,0x10
 156:	cmp    rcx,rsi
 159:	jne    140 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x140>
 15b:	test   r8b,0x3
 15f:	je     1dc <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1dc>
 161:	mov    rsi,QWORD PTR [rsp+0x20]
 166:	mov    r11,rsi
 169:	cmp    rsi,r13
 16c:	je     1be <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1be>
 16e:	mov    rsi,r8
 171:	and    esi,0x3
 174:	mov    QWORD PTR [rsp+0x18],rsi
 179:	mov    rsi,QWORD PTR [rsp+0x8]
 17e:	lea    r15,[r9+r11*1]
 182:	movaps xmm1,xmm2
 185:	lea    rbp,[r11+r14*1]
 189:	shufps xmm1,xmm1,0xe0
 18d:	movq   xmm1,xmm1
 191:	movq   xmm0,QWORD PTR [rsi+r15*4]
 197:	mov    rsi,QWORD PTR [rsp+0x18]
 19c:	mulps  xmm0,xmm1
 19f:	movq   xmm1,QWORD PTR [r12+rbp*4]
 1a5:	movq   xmm0,xmm0
 1a9:	addps  xmm0,xmm1
 1ac:	movlps QWORD PTR [r12+rbp*4],xmm0
 1b1:	test   sil,0x1
 1b5:	je     1dc <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1dc>
 1b7:	and    rsi,0xfffffffffffffffe
 1bb:	add    rsi,r11
 1be:	mov    r15,QWORD PTR [rsp+0x8]
 1c3:	lea    r11,[r14+rsi*1]
 1c7:	add    rsi,r9
 1ca:	mulss  xmm2,DWORD PTR [r15+rsi*4]
 1d0:	addss  xmm2,DWORD PTR [r12+r11*4]
 1d6:	movss  DWORD PTR [r12+r11*4],xmm2
 1dc:	add    rdi,0x4
 1e0:	cmp    QWORD PTR [rsp+0x10],rdi
 1e5:	je     2c0 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x2c0>
 1eb:	sub    r10,rbx
 1ee:	movss  xmm2,DWORD PTR [rdi]
 1f2:	add    r9,r8
 1f5:	add    rdx,rbx
 1f8:	cmp    r10,0x8
 1fc:	ja     121 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x121>
 202:	mov    rbp,QWORD PTR [rsp+0x28]
 207:	mov    r11,QWORD PTR [rsp+0x30]
 20c:	mov    r15,QWORD PTR [rsp+0x38]
 211:	xor    esi,esi
 213:	xchg   ax,ax
 215:	data16 cs nop WORD PTR [rax+rax*1+0x0]
 220:	movss  xmm0,DWORD PTR [rdx+rsi*4]
 225:	mulss  xmm0,xmm2
 229:	addss  xmm0,DWORD PTR [rax+rsi*4]
 22e:	movss  DWORD PTR [rax+rsi*4],xmm0
 233:	add    rsi,0x1
 237:	cmp    rsi,r8
 23a:	jb     220 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x220>
 23c:	add    rdi,0x4
 240:	add    r9,r8
 243:	add    rdx,rbx
 246:	sub    r10,rbx
 249:	cmp    QWORD PTR [rsp+0x10],rdi
 24e:	jne    fa <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xfa>
 254:	nop
 255:	data16 cs nop WORD PTR [rax+rax*1+0x0]
 260:	mov    rdx,QWORD PTR [rsp+0x50]
 265:	add    rbp,0x1
 269:	add    r14,r8
 26c:	add    rax,rbx
 26f:	add    QWORD PTR [rsp+0x10],rdx
 274:	add    r11,r15
 277:	cmp    rbp,QWORD PTR [rsp+0x48]
 27c:	jb     e0 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xe0>
 282:	add    rsp,0x68
 286:	pop    rbx
 287:	pop    rbp
 288:	pop    r12
 28a:	pop    r13
 28c:	pop    r14
 28e:	pop    r15
 290:	ret
 291:	mov    rax,rcx
 294:	imul   rax,r8
 298:	mov    rdx,rax
 29b:	shl    rdx,0x2
 29f:	je     282 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x282>
 2a1:	add    rsp,0x68
 2a5:	mov    rdi,r12
 2a8:	xor    esi,esi
 2aa:	pop    rbx
 2ab:	pop    rbp
 2ac:	pop    r12
 2ae:	pop    r13
 2b0:	pop    r14
 2b2:	pop    r15
 2b4:	jmp    2b9 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x2b9>
			2b5: R_X86_64_PLT32	memset-0x4
 2b9:	nop    DWORD PTR [rax+0x0]
 2c0:	mov    rbp,QWORD PTR [rsp+0x28]
 2c5:	mov    r11,QWORD PTR [rsp+0x30]
 2ca:	mov    r15,QWORD PTR [rsp+0x38]
 2cf:	jmp    260 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x260>
 2d1:	mov    QWORD PTR [rsp+0x18],r8
 2d6:	xor    r11d,r11d
 2d9:	jmp    179 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x179>
 2de:	ret

Disassembly of section .text.unlikely:

0000000000000000 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]>:
   0:	mov    edi,0x10
   5:	call   a <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0xa>
			6: R_X86_64_PLT32	__cxa_allocate_exception-0x4
   a:	lea    rsi,[rip+0x0]        # 11 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x11>
			d: R_X86_64_PC32	.LC1-0x4
  11:	mov    rdi,rax
  14:	mov    rbx,rax
  17:	call   1c <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x1c>
			18: R_X86_64_PLT32	std::invalid_argument::invalid_argument(char const*)-0x4
  1c:	mov    rdx,QWORD PTR [rip+0x0]        # 23 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x23>
			1f: R_X86_64_REX_GOTPCRELX	std::invalid_argument::~invalid_argument()-0x4
  23:	lea    rsi,[rip+0x0]        # 2a <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x2a>
			26: R_X86_64_PC32	typeinfo for std::invalid_argument-0x4
  2a:	mov    rdi,rbx
  2d:	call   32 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x32>
			2e: R_X86_64_PLT32	__cxa_throw-0x4
  32:	mov    edi,0x10
  37:	call   3c <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x3c>
			38: R_X86_64_PLT32	__cxa_allocate_exception-0x4
  3c:	lea    rsi,[rip+0x0]        # 43 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x43>
			3f: R_X86_64_PC32	.LC0-0x4
  43:	mov    rdi,rax
  46:	mov    rbx,rax
  49:	call   4e <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x4e>
			4a: R_X86_64_PLT32	std::invalid_argument::invalid_argument(char const*)-0x4
  4e:	mov    rdx,QWORD PTR [rip+0x0]        # 55 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x55>
			51: R_X86_64_REX_GOTPCRELX	std::invalid_argument::~invalid_argument()-0x4
  55:	lea    rsi,[rip+0x0]        # 5c <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x5c>
			58: R_X86_64_PC32	typeinfo for std::invalid_argument-0x4
  5c:	mov    rdi,rbx
  5f:	call   64 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x64>
			60: R_X86_64_PLT32	__cxa_throw-0x4
  64:	endbr64
  68:	mov    rbp,rax
  6b:	mov    rdi,rbx
  6e:	call   73 <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x73>
			6f: R_X86_64_PLT32	__cxa_free_exception-0x4
  73:	mov    rdi,rbp
  76:	call   7b <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x7b>
			77: R_X86_64_PLT32	_Unwind_Resume-0x4
  7b:	endbr64
  7f:	mov    rbp,rax
  82:	mov    rdi,rbx
  85:	call   8a <mini_gpu::matmul_cpu_ikj(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x8a>
			86: R_X86_64_PLT32	__cxa_free_exception-0x4
  8a:	mov    rdi,rbp
  8d:	call   92 <.LC1+0x52>
			8e: R_X86_64_PLT32	_Unwind_Resume-0x4
