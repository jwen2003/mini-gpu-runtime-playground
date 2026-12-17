Disassembly of section .text:

0000000000000000 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)>:
   0:	test   rcx,rcx
   3:	je     70 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x70>
   5:	test   r8,r8
   8:	je     70 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x70>
   a:	push   r14
   c:	mov    rax,rdi
   f:	mov    rdi,rdx
  12:	push   rbx
  13:	sub    rsp,0x8
  17:	test   rdx,rdx
  1a:	je     20 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x20>
			1c: R_X86_64_PC32	.text.unlikely+0x2e
  20:	test   r9,r9
  23:	je     48 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x48>
  25:	test   rax,rax
  28:	je     2e <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x2e>
			2a: R_X86_64_PC32	.text.unlikely-0x4
  2e:	test   rsi,rsi
  31:	je     37 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x37>
			33: R_X86_64_PC32	.text.unlikely-0x4
  37:	add    rsp,0x8
  3b:	mov    eax,0x1
  40:	pop    rbx
  41:	pop    r14
  43:	ret
  44:	nop    DWORD PTR [rax+0x0]
  48:	imul   rcx,r8
  4c:	test   rcx,rcx
  4f:	je     61 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x61>
  51:	mov    rdx,rcx
  54:	shl    rdx,0x2
  58:	je     61 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x61>
  5a:	xor    esi,esi
  5c:	call   61 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x61>
			5d: R_X86_64_PLT32	memset-0x4
  61:	add    rsp,0x8
  65:	xor    eax,eax
  67:	pop    rbx
  68:	pop    r14
  6a:	ret
  6b:	nop    DWORD PTR [rax+rax*1+0x0]
  70:	xor    eax,eax
  72:	ret
  73:	xchg   ax,ax
  75:	data16 cs nop WORD PTR [rax+rax*1+0x0]

0000000000000080 <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)>:
  80:	endbr64
  84:	push   r15
  86:	mov    r15,rcx
  89:	push   r14
  8b:	mov    r14,rdx
  8e:	push   r13
  90:	push   r12
  92:	push   rbp
  93:	mov    rbp,rsi
  96:	push   rbx
  97:	mov    rbx,rdi
  9a:	sub    rsp,0x38
  9e:	mov    QWORD PTR [rsp+0x8],rcx
  a3:	mov    QWORD PTR [rsp+0x10],r9
  a8:	mov    QWORD PTR [rsp],r8
  ac:	call   0 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)>
  b1:	test   al,al
  b3:	je     262 <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1e2>
  b9:	mov    r8,QWORD PTR [rsp]
  bd:	test   r8,r8
  c0:	je     262 <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1e2>
  c6:	test   r15,r15
  c9:	je     262 <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1e2>
  cf:	mov    r9,QWORD PTR [rsp+0x10]
  d4:	mov    QWORD PTR [rsp],rbp
  d8:	mov    rdi,r8
  db:	lea    rsi,[r8+r8*2]
  df:	shl    rdi,0x4
  e3:	shl    rsi,0x2
  e7:	xor    ecx,ecx
  e9:	mov    r15,r14
  ec:	lea    rax,[r9-0x1]
  f0:	lea    r13,[r8*4+0x0]
  f8:	mov    QWORD PTR [rsp+0x20],rax
  fd:	mov    rax,r9
 100:	shr    rax,0x2
 104:	shl    rax,0x4
 108:	mov    QWORD PTR [rsp+0x18],rax
 10d:	mov    rax,r9
 110:	and    rax,0xfffffffffffffffc
 114:	mov    QWORD PTR [rsp+0x10],rax
 119:	nop    DWORD PTR [rax+0x0]
 120:	mov    r14,r15
 123:	xor    r11d,r11d
 126:	xor    r12d,r12d
 129:	test   r9,r9
 12c:	je     2a1 <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x221>
 132:	mov    QWORD PTR [rsp+0x28],r15
 137:	nop    WORD PTR [rax+rax*1+0x0]
 140:	cmp    QWORD PTR [rsp+0x20],0x2
 146:	jbe    296 <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x216>
 14c:	mov    rdx,QWORD PTR [rsp+0x10]
 151:	mov    rax,QWORD PTR [rsp+0x18]
 156:	lea    r10,[rbx+r11*4]
 15a:	pxor   xmm1,xmm1
 15e:	lea    r15,[rax+r10*1]
 162:	mov    rax,QWORD PTR [rsp]
 166:	cs nop WORD PTR [rax+rax*1+0x0]
 170:	movss  xmm0,DWORD PTR [rax+rsi*1]
 175:	movss  xmm2,DWORD PTR [rax+r8*8]
 17b:	add    r10,0x10
 17f:	movss  xmm3,DWORD PTR [rax+r8*4]
 185:	movups xmm4,XMMWORD PTR [r10-0x10]
 18a:	unpcklps xmm2,xmm0
 18d:	movss  xmm0,DWORD PTR [rax]
 191:	add    rax,rdi
 194:	unpcklps xmm0,xmm3
 197:	movlhps xmm0,xmm2
 19a:	mulps  xmm0,xmm4
 19d:	addss  xmm1,xmm0
 1a1:	movaps xmm2,xmm0
 1a4:	shufps xmm2,xmm0,0x55
 1a8:	addss  xmm2,xmm1
 1ac:	movaps xmm1,xmm0
 1af:	unpckhps xmm1,xmm0
 1b2:	shufps xmm0,xmm0,0xff
 1b6:	addss  xmm1,xmm2
 1ba:	addss  xmm1,xmm0
 1be:	cmp    r10,r15
 1c1:	jne    170 <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xf0>
 1c3:	test   r9b,0x3
 1c7:	je     278 <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1f8>
 1cd:	mov    rax,r8
 1d0:	lea    r15,[rdx+r11*1]
 1d4:	imul   rax,rdx
 1d8:	movss  xmm0,DWORD PTR [rbx+r15*4]
 1de:	lea    r10,[rax+rcx*1]
 1e2:	mulss  xmm0,DWORD PTR [rbp+r10*4+0x0]
 1e9:	lea    r10,[rdx+0x1]
 1ed:	addss  xmm0,xmm1
 1f1:	cmp    r10,r9
 1f4:	jae    22d <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1ad>
 1f6:	add    rax,r8
 1f9:	add    r10,r11
 1fc:	add    rdx,0x2
 200:	add    rax,rcx
 203:	movss  xmm1,DWORD PTR [rbx+r10*4]
 209:	mulss  xmm1,DWORD PTR [rbp+rax*4+0x0]
 20f:	addss  xmm0,xmm1
 213:	cmp    rdx,r9
 216:	jae    22d <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1ad>
 218:	add    rax,r8
 21b:	add    rdx,r11
 21e:	movss  xmm1,DWORD PTR [rbp+rax*4+0x0]
 224:	mulss  xmm1,DWORD PTR [rbx+rdx*4]
 229:	addss  xmm0,xmm1
 22d:	movss  DWORD PTR [r14],xmm0
 232:	add    r12,0x1
 236:	add    r14,r13
 239:	add    r11,r9
 23c:	cmp    QWORD PTR [rsp+0x8],r12
 241:	jne    140 <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xc0>
 247:	mov    r15,QWORD PTR [rsp+0x28]
 24c:	add    rcx,0x1
 250:	add    QWORD PTR [rsp],0x4
 255:	add    r15,0x4
 259:	cmp    r8,rcx
 25c:	jne    120 <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xa0>
 262:	add    rsp,0x38
 266:	pop    rbx
 267:	pop    rbp
 268:	pop    r12
 26a:	pop    r13
 26c:	pop    r14
 26e:	pop    r15
 270:	ret
 271:	nop    DWORD PTR [rax+0x0]
 278:	movss  DWORD PTR [r14],xmm1
 27d:	add    r12,0x1
 281:	add    r14,r13
 284:	add    r11,QWORD PTR [rsp+0x10]
 289:	cmp    r12,QWORD PTR [rsp+0x8]
 28e:	jne    151 <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xd1>
 294:	jmp    247 <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1c7>
 296:	xor    edx,edx
 298:	pxor   xmm1,xmm1
 29c:	jmp    1cd <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x14d>
 2a1:	mov    r11,QWORD PTR [rsp+0x8]
 2a6:	mov    rax,r15
 2a9:	xor    edx,edx
 2ab:	lea    r10,[rdx+0x1]
 2af:	mov    DWORD PTR [rax],0x0
 2b5:	cmp    r11,r10
 2b8:	je     24c <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1cc>
 2ba:	add    rdx,0x2
 2be:	mov    DWORD PTR [rax+r13*1],0x0
 2c6:	lea    rax,[rax+r13*2]
 2ca:	cmp    r11,rdx
 2cd:	jne    2ab <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x22b>
 2cf:	jmp    24c <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1cc>
 2d4:	nop
 2d5:	data16 cs nop WORD PTR [rax+rax*1+0x0]

00000000000002e0 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)>:
 2e0:	endbr64
 2e4:	push   r15
 2e6:	push   r14
 2e8:	push   r13
 2ea:	mov    r13,rcx
 2ed:	push   r12
 2ef:	mov    r12,rsi
 2f2:	push   rbp
 2f3:	mov    rbp,rdx
 2f6:	push   rbx
 2f7:	mov    rbx,r8
 2fa:	sub    rsp,0x48
 2fe:	mov    QWORD PTR [rsp+0x30],rdi
 303:	mov    QWORD PTR [rsp+0x8],r9
 308:	call   0 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)>
 30d:	test   al,al
 30f:	je     555 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x275>
 315:	mov    rax,r13
 318:	mov    r9,QWORD PTR [rsp+0x8]
 31d:	imul   rax,rbx
 321:	test   rax,rax
 324:	je     33e <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x5e>
 326:	shl    rax,0x2
 32a:	mov    rdx,rax
 32d:	je     33e <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x5e>
 32f:	xor    esi,esi
 331:	mov    rdi,rbp
 334:	call   339 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x59>
			335: R_X86_64_PLT32	memset-0x4
 339:	mov    r9,QWORD PTR [rsp+0x8]
 33e:	test   r9,r9
 341:	je     555 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x275>
 347:	test   r13,r13
 34a:	je     555 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x275>
 350:	test   rbx,rbx
 353:	je     555 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x275>
 359:	lea    rdx,[rbp-0x4]
 35d:	lea    rax,[rbx-0x1]
 361:	xor    r10d,r10d
 364:	xor    esi,esi
 366:	sub    rdx,r12
 369:	lea    r11,[rbx*4+0x0]
 371:	mov    QWORD PTR [rsp+0x10],rax
 376:	lea    r15,[r9*4+0x0]
 37e:	mov    QWORD PTR [rsp+0x8],rdx
 383:	mov    rdx,rbx
 386:	mov    rax,r12
 389:	mov    QWORD PTR [rsp+0x38],r11
 38e:	shr    rdx,0x2
 392:	shl    rdx,0x4
 396:	cs nop WORD PTR [rax+rax*1+0x0]
 3a0:	mov    rdi,QWORD PTR [rsp+0x30]
 3a5:	mov    QWORD PTR [rsp+0x28],rsi
 3aa:	lea    r14,[r12+r10*4]
 3ae:	xor    ecx,ecx
 3b0:	mov    QWORD PTR [rsp+0x20],r14
 3b5:	mov    r14,r9
 3b8:	lea    r8,[rdi+rsi*4]
 3bc:	xor    edi,edi
 3be:	movss  xmm2,DWORD PTR [r8]
 3c3:	cmp    rbx,0x1
 3c7:	je     4d0 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1f0>
 3cd:	mov    QWORD PTR [rsp+0x18],r14
 3d2:	mov    r14,QWORD PTR [rsp+0x8]
 3d7:	mov    rsi,rcx
 3da:	sub    rsi,r10
 3dd:	lea    rsi,[r14+rsi*4]
 3e1:	cmp    rsi,0x8
 3e5:	jbe    4cb <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1eb>
 3eb:	cmp    QWORD PTR [rsp+0x10],0x2
 3f1:	jbe    570 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x290>
 3f7:	movaps xmm1,xmm2
 3fa:	lea    r9,[rbp+rcx*4+0x0]
 3ff:	xor    esi,esi
 401:	shufps xmm1,xmm1,0x0
 405:	nop    DWORD PTR [rax+rax*1+0x0]
 40a:	data16 cs nop WORD PTR [rax+rax*1+0x0]
 415:	data16 cs nop WORD PTR [rax+rax*1+0x0]
 420:	movups xmm0,XMMWORD PTR [rax+rsi*1]
 424:	movups xmm3,XMMWORD PTR [r9+rsi*1]
 429:	mulps  xmm0,xmm1
 42c:	addps  xmm0,xmm3
 42f:	movups XMMWORD PTR [r9+rsi*1],xmm0
 434:	add    rsi,0x10
 438:	cmp    rsi,rdx
 43b:	jne    420 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x140>
 43d:	test   bl,0x3
 440:	je     4ae <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1ce>
 442:	mov    r9,rbx
 445:	mov    rsi,rbx
 448:	and    r9d,0x3
 44c:	and    rsi,0xfffffffffffffffc
 450:	cmp    r9,0x1
 454:	je     493 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1b3>
 456:	lea    r14,[r10+rsi*1]
 45a:	movaps xmm1,xmm2
 45d:	lea    r11,[rcx+rsi*1]
 461:	movq   xmm0,QWORD PTR [r12+r14*4]
 467:	shufps xmm1,xmm1,0xe0
 46b:	movq   xmm1,xmm1
 46f:	mulps  xmm0,xmm1
 472:	movq   xmm1,QWORD PTR [rbp+r11*4+0x0]
 479:	movq   xmm0,xmm0
 47d:	addps  xmm0,xmm1
 480:	movlps QWORD PTR [rbp+r11*4+0x0],xmm0
 486:	test   r9b,0x1
 48a:	je     4ae <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x1ce>
 48c:	and    r9,0xfffffffffffffffe
 490:	add    rsi,r9
 493:	lea    r9,[rcx+rsi*1]
 497:	add    rsi,r10
 49a:	mulss  xmm2,DWORD PTR [r12+rsi*4]
 4a0:	addss  xmm2,DWORD PTR [rbp+r9*4+0x0]
 4a7:	movss  DWORD PTR [rbp+r9*4+0x0],xmm2
 4ae:	add    rdi,0x1
 4b2:	cmp    rdi,r13
 4b5:	je     564 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x284>
 4bb:	add    r8,r15
 4be:	add    rcx,rbx
 4c1:	movss  xmm2,DWORD PTR [r8]
 4c6:	jmp    3d2 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xf2>
 4cb:	mov    r14,QWORD PTR [rsp+0x18]
 4d0:	lea    rsi,[rbp+rcx*4+0x0]
 4d5:	mov    r9,QWORD PTR [rsp+0x20]
 4da:	add    rcx,rbx
 4dd:	lea    r11,[rbp+rcx*4+0x0]
 4e2:	nop    DWORD PTR [rax+rax*1+0x0]
 4ea:	data16 cs nop WORD PTR [rax+rax*1+0x0]
 4f5:	data16 cs nop WORD PTR [rax+rax*1+0x0]
 500:	movss  xmm0,DWORD PTR [r9]
 505:	add    rsi,0x4
 509:	add    r9,0x4
 50d:	mulss  xmm0,xmm2
 511:	addss  xmm0,DWORD PTR [rsi-0x4]
 516:	movss  DWORD PTR [rsi-0x4],xmm0
 51b:	cmp    rsi,r11
 51e:	jne    500 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x220>
 520:	add    rdi,0x1
 524:	add    r8,r15
 527:	cmp    r13,rdi
 52a:	jne    3be <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xde>
 530:	mov    rsi,QWORD PTR [rsp+0x28]
 535:	mov    r9,r14
 538:	nop    DWORD PTR [rax+rax*1+0x0]
 540:	add    rsi,0x1
 544:	add    rax,QWORD PTR [rsp+0x38]
 549:	add    r10,rbx
 54c:	cmp    r9,rsi
 54f:	jne    3a0 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xc0>
 555:	add    rsp,0x48
 559:	pop    rbx
 55a:	pop    rbp
 55b:	pop    r12
 55d:	pop    r13
 55f:	pop    r14
 561:	pop    r15
 563:	ret
 564:	mov    rsi,QWORD PTR [rsp+0x28]
 569:	mov    r9,QWORD PTR [rsp+0x18]
 56e:	jmp    540 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x260>
 570:	mov    r9,rbx
 573:	xor    esi,esi
 575:	jmp    456 <mini_gpu::matmul_cpu_kij(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x176>
 57a:	nop    WORD PTR [rax+rax*1+0x0]

0000000000000580 <mini_gpu::matmul_cpu_jki(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)>:
 580:	endbr64
 584:	push   r15
 586:	mov    r15,rdx
 589:	push   r14
 58b:	mov    r14,rsi
 58e:	push   r13
 590:	mov    r13,r8
 593:	push   r12
 595:	mov    r12,rdi
 598:	push   rbp
 599:	mov    rbp,r9
 59c:	push   rbx
 59d:	mov    rbx,rcx
 5a0:	sub    rsp,0x8
 5a4:	call   0 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)>
 5a9:	test   al,al
 5ab:	je     661 <mini_gpu::matmul_cpu_jki(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xe1>
 5b1:	mov    rax,rbx
 5b4:	imul   rax,r13
 5b8:	test   rax,rax
 5bb:	je     5d0 <mini_gpu::matmul_cpu_jki(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x50>
 5bd:	shl    rax,0x2
 5c1:	mov    rdx,rax
 5c4:	je     5d0 <mini_gpu::matmul_cpu_jki(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x50>
 5c6:	xor    esi,esi
 5c8:	mov    rdi,r15
 5cb:	call   5d0 <mini_gpu::matmul_cpu_jki(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x50>
			5cc: R_X86_64_PLT32	memset-0x4
 5d0:	test   r13,r13
 5d3:	je     661 <mini_gpu::matmul_cpu_jki(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xe1>
 5d9:	test   rbp,rbp
 5dc:	je     661 <mini_gpu::matmul_cpu_jki(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xe1>
 5e2:	test   rbx,rbx
 5e5:	je     661 <mini_gpu::matmul_cpu_jki(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xe1>
 5e7:	mov    r11,r15
 5ea:	mov    rax,r14
 5ed:	lea    rsi,[r13*4+0x0]
 5f5:	xor    ecx,ecx
 5f7:	lea    rdi,[rbp*4+0x0]
 5ff:	nop
 600:	mov    r15,r12
 603:	mov    r14,rax
 606:	xor    r10d,r10d
 609:	nop    DWORD PTR [rax+0x0]
 610:	movss  xmm1,DWORD PTR [r14]
 615:	mov    r9,r15
 618:	mov    rdx,r11
 61b:	xor    r8d,r8d
 61e:	xchg   ax,ax
 620:	movss  xmm0,DWORD PTR [r9]
 625:	add    r8,0x1
 629:	add    r9,rdi
 62c:	mulss  xmm0,xmm1
 630:	addss  xmm0,DWORD PTR [rdx]
 634:	movss  DWORD PTR [rdx],xmm0
 638:	add    rdx,rsi
 63b:	cmp    rbx,r8
 63e:	jne    620 <mini_gpu::matmul_cpu_jki(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xa0>
 640:	add    r10,0x1
 644:	add    r14,rsi
 647:	add    r15,0x4
 64b:	cmp    rbp,r10
 64e:	jne    610 <mini_gpu::matmul_cpu_jki(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x90>
 650:	add    rcx,0x1
 654:	add    r11,0x4
 658:	add    rax,0x4
 65c:	cmp    r13,rcx
 65f:	jne    600 <mini_gpu::matmul_cpu_jki(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x80>
 661:	add    rsp,0x8
 665:	pop    rbx
 666:	pop    rbp
 667:	pop    r12
 669:	pop    r13
 66b:	pop    r14
 66d:	pop    r15
 66f:	ret

0000000000000670 <mini_gpu::matmul_cpu_kji(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)>:
 670:	endbr64
 674:	push   r15
 676:	mov    r15,rdi
 679:	push   r14
 67b:	mov    r14,rsi
 67e:	push   r13
 680:	mov    r13,r9
 683:	push   r12
 685:	mov    r12,rdx
 688:	push   rbp
 689:	mov    rbp,r8
 68c:	push   rbx
 68d:	mov    rbx,rcx
 690:	sub    rsp,0x8
 694:	call   0 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)>
 699:	test   al,al
 69b:	je     75d <mini_gpu::matmul_cpu_kji(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xed>
 6a1:	mov    rax,rbx
 6a4:	imul   rax,rbp
 6a8:	test   rax,rax
 6ab:	je     6c0 <mini_gpu::matmul_cpu_kji(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x50>
 6ad:	shl    rax,0x2
 6b1:	mov    rdx,rax
 6b4:	je     6c0 <mini_gpu::matmul_cpu_kji(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x50>
 6b6:	xor    esi,esi
 6b8:	mov    rdi,r12
 6bb:	call   6c0 <mini_gpu::matmul_cpu_kji(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x50>
			6bc: R_X86_64_PLT32	memset-0x4
 6c0:	test   r13,r13
 6c3:	je     75d <mini_gpu::matmul_cpu_kji(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xed>
 6c9:	test   rbp,rbp
 6cc:	je     75d <mini_gpu::matmul_cpu_kji(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xed>
 6d2:	test   rbx,rbx
 6d5:	je     75d <mini_gpu::matmul_cpu_kji(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xed>
 6db:	mov    r10,r15
 6de:	lea    rsi,[rbp*4+0x0]
 6e6:	lea    rdi,[r13*4+0x0]
 6ee:	xor    eax,eax
 6f0:	mov    r11,r12
 6f3:	xor    r9d,r9d
 6f6:	cs nop WORD PTR [rax+rax*1+0x0]
 700:	movss  xmm1,DWORD PTR [r14+r9*4]
 706:	mov    r8,r10
 709:	mov    rdx,r11
 70c:	xor    ecx,ecx
 70e:	nop    DWORD PTR [rax+0x0]
 715:	data16 cs nop WORD PTR [rax+rax*1+0x0]
 720:	movss  xmm0,DWORD PTR [r8]
 725:	add    rcx,0x1
 729:	add    r8,rdi
 72c:	mulss  xmm0,xmm1
 730:	addss  xmm0,DWORD PTR [rdx]
 734:	movss  DWORD PTR [rdx],xmm0
 738:	add    rdx,rsi
 73b:	cmp    rbx,rcx
 73e:	jne    720 <mini_gpu::matmul_cpu_kji(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0xb0>
 740:	add    r9,0x1
 744:	add    r11,0x4
 748:	cmp    rbp,r9
 74b:	jne    700 <mini_gpu::matmul_cpu_kji(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x90>
 74d:	add    rax,0x1
 751:	add    r10,0x4
 755:	add    r14,rsi
 758:	cmp    r13,rax
 75b:	jne    6f0 <mini_gpu::matmul_cpu_kji(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x80>
 75d:	add    rsp,0x8
 761:	pop    rbx
 762:	pop    rbp
 763:	pop    r12
 765:	pop    r13
 767:	pop    r14
 769:	pop    r15
 76b:	ret

Disassembly of section .text.unlikely:

0000000000000000 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]>:
   0:	mov    edi,0x10
   5:	call   a <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0xa>
			6: R_X86_64_PLT32	__cxa_allocate_exception-0x4
   a:	lea    rsi,[rip+0x0]        # 11 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x11>
			d: R_X86_64_PC32	.LC1-0x4
  11:	mov    rdi,rax
  14:	mov    rbx,rax
  17:	call   1c <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x1c>
			18: R_X86_64_PLT32	std::invalid_argument::invalid_argument(char const*)-0x4
  1c:	mov    rdx,QWORD PTR [rip+0x0]        # 23 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x23>
			1f: R_X86_64_REX_GOTPCRELX	std::invalid_argument::~invalid_argument()-0x4
  23:	lea    rsi,[rip+0x0]        # 2a <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x2a>
			26: R_X86_64_PC32	typeinfo for std::invalid_argument-0x4
  2a:	mov    rdi,rbx
  2d:	call   32 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x32>
			2e: R_X86_64_PLT32	__cxa_throw-0x4
  32:	mov    edi,0x10
  37:	call   3c <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x3c>
			38: R_X86_64_PLT32	__cxa_allocate_exception-0x4
  3c:	lea    rsi,[rip+0x0]        # 43 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x43>
			3f: R_X86_64_PC32	.LC0-0x4
  43:	mov    rdi,rax
  46:	mov    rbx,rax
  49:	call   4e <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x4e>
			4a: R_X86_64_PLT32	std::invalid_argument::invalid_argument(char const*)-0x4
  4e:	mov    rdx,QWORD PTR [rip+0x0]        # 55 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x55>
			51: R_X86_64_REX_GOTPCRELX	std::invalid_argument::~invalid_argument()-0x4
  55:	lea    rsi,[rip+0x0]        # 5c <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x5c>
			58: R_X86_64_PC32	typeinfo for std::invalid_argument-0x4
  5c:	mov    rdi,rbx
  5f:	call   64 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x64>
			60: R_X86_64_PLT32	__cxa_throw-0x4
  64:	endbr64
  68:	mov    r14,rax
  6b:	mov    rdi,rbx
  6e:	call   73 <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x73>
			6f: R_X86_64_PLT32	__cxa_free_exception-0x4
  73:	mov    rdi,r14
  76:	call   7b <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x7b>
			77: R_X86_64_PLT32	_Unwind_Resume-0x4
  7b:	endbr64
  7f:	mov    r14,rax
  82:	mov    rdi,rbx
  85:	call   8a <mini_gpu::(anonymous namespace)::prepare(float const*, float const*, float*, unsigned long, unsigned long, unsigned long) [clone .cold]+0x8a>
			86: R_X86_64_PLT32	__cxa_free_exception-0x4
  8a:	mov    rdi,r14
  8d:	call   92 <mini_gpu::matmul_cpu_jik(float const*, float const*, float*, unsigned long, unsigned long, unsigned long)+0x12>
			8e: R_X86_64_PLT32	_Unwind_Resume-0x4
