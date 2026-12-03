# 8개 Lab의 정답과 실제 실행 화면

현재 기본 CPU는 HY-RV P1/Q0의 `ant_j0`입니다. 아래 참고 화면과 수치는 최신 P1 코어로 8개 Lab을 다시 실행한 결과입니다.
[실행 기록](reference-results.json)의 소스·preset·메모리 설정과 함께 읽으세요.
기존 teaching-core 결과와 화면은 [과거 실행 기록](historical/teaching-reference-results.json)과
[과거 화면 목록](historical/teaching-screenshots/lab01.png)에 보존했습니다.
[현재 P1 검증](current-validation.md)에서 새 실행의 판정 범위를 확인하세요.

각 실습을 완료했을 때 확인할 결과를 모았습니다. 아래 이미지는 실습 코드를
Spike와 Verilator에서 실행한 뒤 결과 페이지를 브라우저로 연 **실제 화면 캡처**입니다.
실행한 소스와 판정·측정값은 [실행 기록](reference-results.json)에 함께 보관합니다.
사이클 수는 아래 기준 환경의 관측값입니다. 컴파일러나 실행 조건을 바꾼 경우에는
자신의 측정값을 기록하세요.

## 내가 작성한 application도 실행할 수 있나요?

네. Lab 02부터 `student/main.c`를 작성하거나 수정해서 실행합니다.
하나의 ELF를 두 실행기에 넣고 **정답 검사·결과 슬롯·완료 상태·콘솔 출력**을 비교합니다.

```text
나의 C / assembly 코드 → RISC-V GCC → 같은 program.elf
                                      ├─ Spike: ISA 기능 기준 결과
                                      └─ Verilator: 교육용 RTL CPU 실행
                                                 + cycles / 명령어 / RTL trace
```

```sh
make sw-sim SOURCE=student/main.c
make hw-sim SOURCE=student/main.c
make compare SOURCE=student/main.c
```

이 실습의 대상은 저장소에 포함된 **교육용 RV32IM CPU와 작은 C runtime을 사용하는
bare-metal 프로그램**입니다. 정수 연산, 배열, 반복문, 함수, 제한된 `printf`와 정답
검사를 이용할 수 있습니다. 추가 라이브러리와 운영체제 서비스는 해당 실행 환경에
맞게 준비해야 합니다. Spike는 기능의 기준이고, 아래 성능·사이클·파형 관찰은 RTL
시뮬레이션에서 얻습니다. 공개 HTML은 안내와 참고 결과를 보여주며, 각자의 새 실행은
Linux 작업 환경에서 수행합니다.

| Lab | 정답 또는 완료 조건 |
| --- | --- |
| [01](#lab-01) | `sum=22, xor=0x00000014`; 4개 check 일치; smoke 17/17 |
| [02](#lab-02) | 기본 `sum=36`; 마지막 입력 8→10으로 바꾸면 `sum=38` |
| [03](#lab-03) | 처음에는 actual 24 / expected 99로 FAIL; 수정하면 PASS |
| [04](#lab-04) | `sum=36`을 유지하면서 자신의 load·add·branch 실행을 cycle viewer에서 확인 |
| [05](#lab-05) | O0·O2 모두 `sum(1..16)=136`; 각각 ROI·CSR 측정값 기록 |
| [06](#lab-06) | 세 메모리 조건 모두 `sum=36`; 명령어 수를 유지하면서 지연·대기 관찰 |
| [07](#lab-07) | 입력/출력 이미지와 전체 pixel 기준값 일치; grayscale·Sobel 결과 확인 |
| [08](#lab-08) | 자신의 정답 검사와 두 backend 비교 PASS; 기준/변경 실험과 증거 패키지 보존 |
| [09](#lab-09) | TODO 3개 완료 후 `dot=-105896` PASS; `lab09-check` 7/7 + 17/17; ROI 16,413 → 3,356 cycles (4.89×) |
| [10](#lab-10) | TODO 4개 완료 후 PASS; `lab10-check` 16/16 + 17/17; `ext-compare` PASS, latency별 3,358 → 7,228 cycles |
| [11](#lab-11) | `dot4_mac` @2.0 ns: 1.53 kGE, flip-flop 98, latch 0, loop 0, WNS ≥ 0; latch·loop 변형은 의도대로 `CHECK FAILED` |
| [12](#lab-12) | `dot4_mac` 130 compare point `SUCCEEDED`; ECO 변형은 `FAILED` (`acc` 32 bit); CPU `SUCCEEDED` (unmatched 32 = x0) |
| [13](#lab-13) | random 1.3150 mW, 2.630 pJ/연산, annotation 100%; sparse·zero·clock gating·pipeline 비교 |

## Lab 01

[환경 확인과 첫 실행](course/01-setup.md). 기본 arithmetic 예제는 두 backend에서
`sum=22, xor=0x00000014`를 출력합니다. check 1~4의 값은 각각 **22, 12, 20, 68**입니다.
모든 Actual/Expected가 일치하고 `COMPARE PASS`가 나와야 합니다.
`make test-smoke`의 완료 조건은 **17/17 expected outcomes**이며, 실패 감지용 세 건이
의도대로 거부되는 것도 포함합니다.

![Lab 01 실제 Spike와 RTL arithmetic 실행 결과](screenshots/lab01.png)

## Lab 02

[나의 첫 main()](course/02-first-main.md). 입력 `{1,2,3,4,5,6,7,8}`의 합은 **36**입니다.
콘솔 `sum=36`, check 201 PASS, result slot 0 = 36을 확인합니다.
마지막 입력을 10으로 바꾸고 예상값도 38로 고치면 `sum=38`이 나옵니다.

![Lab 02 직접 작성한 합계 프로그램의 두 backend 결과](screenshots/lab02.png)

[입력 변경 후 실제 sum=38 화면](screenshots/lab02-sum38.png).

## Lab 03

[틀린 결과를 찾아 고치기](course/03-debugging.md). 최초 코드는 최댓값 **24**를
올바르게 구하지만 기대값을 99로 잘못 적었기 때문에 **두 backend 모두 FAIL**입니다.
아래의 빨간 판정이 이 단계에서 예상한 결과입니다. 비교 결과가 일치하더라도
틀린 정답 검사는 PASS가 되지 않습니다.

![Lab 03 의도된 실패 actual 24와 expected 99](screenshots/lab03.png)

기대값을 24로 수정하면 PASS입니다. 다음 단계에서 마지막 입력을 30으로 바꾸면
정답은 30이며, 반복문에서 마지막 원소를 제외하는 오류를 넣으면 actual 24 /
expected 30으로 실패해야 합니다. 원래 반복문으로 복구하면 30으로 통과합니다.

![Lab 03 기대값 수정 후 실제 PASS 결과](screenshots/lab03-fixed.png)

## Lab 04

[명령어와 CPU 실행 관찰](course/04-cycle-viewer.md). Lab 02의 합계 **36**과 PASS를
그대로 유지하면서 프로그램을 등록합니다. 화면에서 자신의 `sum_values` 함수의
명령어·PC·load 요청·실행 상태·retirement를 관찰합니다. 선택한 사이클은 참고 장면이며,
모든 학생이 같은 PC나 같은 사이클을 선택할 필요는 없습니다.

![Lab 04 합계 프로그램을 실행하는 실제 RTL cycle viewer](screenshots/lab04.png)

## Lab 05

[성능 개선을 측정하기](course/05-performance.md). 수업 starter는 **1부터 16까지의
합 136**을 계산합니다. O0·O2의 check 501과 전체 기능 결과가 모두 통과해야 합니다.
`lab_perf_begin/end`의 CSR 구간과 `lab_roi_begin/end`의 RTL marker ROI는 경계가
다르므로 측정값을 별도 열에 기록합니다.

| 설정 | 정답 | ROI cycles | ROI retired | ROI CPI | CSR cycles / retired |
| --- | --- | ---: | ---: | ---: | ---: |
| O0 | 136 · PASS | 626 | 262 | 2.389 | 958 / 436 |
| O2 | 136 · PASS | 155 | 83 | 1.867 | 208 / 112 |


![Lab 05 O0의 실제 ROI와 CSR 성능 보고서](screenshots/lab05-o0.png)

![Lab 05 O2의 실제 ROI와 CSR 성능 보고서](screenshots/lab05.png)

화면의 100 MHz는 시간 환산용 가정입니다. 이 실습에서 관측한 것은 RTL cycles와
retired instructions이며, 실제 칩 주파수나 물리 구현 성능을 검증한 값은 아닙니다.

## Lab 06

[메모리가 느려지면?](course/06-memory.md). 원래 합계 프로그램과 O2 설정을 유지하고
`fast`, `latency3`, `stress`(seed 11)만 바꿉니다. 세 조건에서 정답 **36**, 전체 기능
signature와 ROI 명령어 수를 확인한 뒤 cycles를 비교합니다.

| 메모리 | 정답 | ROI cycles | ROI retired | ROI CPI |
| --- | --- | ---: | ---: | ---: |
| fast | 36 · PASS | 91 | 51 | 1.784 |
| latency3 | 36 · PASS | 204 | 51 | 4.000 |
| stress · seed 11 | 36 · PASS | 328 | 51 | 6.431 |


![Lab 06 메모리 요청이 대기하는 실제 RTL cycle viewer](screenshots/lab06.png)

새 참고 화면은 cycle 22065에서 **data request가 ready를 기다리는 시점**입니다.
이는 ROI 이후 runtime 실행 구간이며, 위 ROI 측정값과 구분합니다. 다른 사이클에서는
instruction response가 backend를 기다리는 backpressure도 관찰할 수 있습니다.
메모리 지연은 데이터 load뿐 아니라 명령어 공급에도 영향을 줍니다.

소문자 q/r는 ready를 기다리는 offered transfer, 대문자 Q/R는 수락된 transfer입니다.
요청을 내는 시점, 수락되는 시점과 응답 시점을 나누어 관찰하세요.

## Lab 07

[눈에 보이는 이미지 처리](course/07-images.md). 필수 첫 입력은 **7×5**이고 다음 실험은
**16×12**입니다. `copy`, `grayscale`, `Sobel`, `pipeline`의 실제 출력 전체를 기준값과
비교합니다. 화면의 컬러 입력과 회색 출력은 해당 프로그램이 dump한 buffer입니다.

![Lab 07 실제 7x5 입력과 grayscale 출력 및 픽셀 검사](screenshots/lab07.png)

한 픽셀의 정답은 `(77*R + 150*G + 29*B + 128) >> 8`로 계산합니다.

위 화면의 좌표 **(2, 2)**에서는 입력 RGB가 **(63, 104, 127)**이며, 식으로 계산한 값은 **94**입니다. 실제 출력 RGB도 **(94, 94, 94)**입니다.

[16×12 실제 영상 처리 화면](screenshots/lab07-16x12.png).
선택 실습의 denoise·cartoon·ball은 64×48로 별도 실행했습니다. ball의 FRAME=24는
장면 번호입니다.

![Lab 07 선택 실습의 실제 64x48 ball 출력](screenshots/lab07-ball.png)

## Lab 08

[재현 가능한 나의 프로젝트](course/08-project.md). 이 Lab에는 모두에게 동일한
숫자나 필수 속도향상 비율이 없습니다. 자신이 정한 입력과 정답 검사를 통과하고,
한 가지 변경의 효과를 근거로 설명하면 됩니다. 아래 참고 실험은 같은 합계 소스·입력·
메모리 조건에서 **컴파일 옵션만 O0→O2**로 바꿨습니다. 두 결과의 정답은 모두 36입니다.

| 버전 | 바꾼 조건 | 정답 | ROI cycles | ROI retired | ROI CPI |
| --- | --- | --- | ---: | ---: | ---: |
| 기준 | O0 | 36 · PASS | 354 | 150 | 2.360 |
| 변경 | O2 | 36 · PASS | 91 | 51 | 1.784 |

이 참고 실험의 cycle speedup은 **3.89×**입니다. 알고리즘은 바꾸지 않았으며 이 수치는 학생 프로젝트의 필수 목표가 아닙니다.


![Lab 08 검증한 candidate 결과를 보존한 실제 offline gallery](screenshots/lab08.png)

각 버전의 source, ELF hash, `build.json`, `result.json`, `performance.json`,
명령어 기록과 trace를 함께 보관합니다. `make export-views`로 만든
`cpu_lab_examples.zip`을 실제로 풀어 참고 화면의 offline gallery를 확인했습니다.
이 ZIP은 viewer 공유용이므로 제출할 소스와 입력은 별도로 포함해야 합니다.

## Lab 09

[Custom instruction 추가하기](course/09-custom-instruction.md). 같은
`docs/course/starter/dot.c`(int8 1024개의 dot product, ROI = `dot_kernel()` 한 번)를
빌드 방식만 바꿔 실행합니다. 모든 PASS 실행의 정답은 `dot = -105896`로 같습니다.

| 단계 | 명령 | 예상 결과 |
| --- | --- | --- |
| 2. 소프트웨어 기준 | `make compare SOURCE=student/dot.c EXT=sw COMMITS=1` | `COMPARE PASS`, ROI 16,413 cycles · 12,309 retired |
| 3. 확장 전 CPU | `make compare SOURCE=student/dot.c EXT=xdot4` | `SW PASS`, `HW FAIL`, `trap: cause=2 … value=0x02d7070b` (의도된 실패) |
| 4–5. TODO 전 | `make lab09-init` 후 같은 명령 + `RTL_DIR=$PWD/student/lab09/rtl` | 같은 illegal-instruction trap |
| 5. TODO 3개 완료 | 위 명령 | `COMPARE PASS`, ROI 3,356 cycles · 1,812 retired |
| 6. 검사 | `make lab09-check` | `EXT-TEST PASS: 7/7 cases`, `REGRESSION PASS: 17/17 cases` |
| 7. 확장 CPU의 소프트웨어 | `EXT=sw RTL_DIR=…/lab09/rtl` | 16,413 cycles (기본 CPU와 동일) |

ROI 기준 **4.89배** 빨라지고 실행 명령어는 12,309 → 1,812개입니다. cycle viewer에서
`lw`는 3 cycle(MEM_REQ·MEM_RESP·MEM_WB), XDOT4는 `add`처럼 1 cycle입니다. word당
loop는 `addi`, `addi`, `lw`, `lw`, XDOT4, `add`, `bne` 7개 명령으로 약 13.1 cycle이며,
소프트웨어는 word당 약 64 cycle입니다. load와 loop 제어가 남기 때문에 21배가 아닙니다.

**구현 비용 (교수자 합성 참고값).** Samsung 28nm LPP 논리 합성(SS 0.9 V 125 °C,
Design Compiler, preset `ant_j0`)이며 배치·배선 전 값입니다. 20 ns는 품질 gate용
완화 조건, 1.0 ns는 속도 비교용으로 일부러 달성 불가능하게 둔 목표입니다.

| CPU | 면적 @20 ns | 면적 @1.0 ns | 가장 긴 register 간 경로 @1.0 ns |
| --- | ---: | ---: | --- |
| 기본 P1 | 14,480 μm² (30.9 kGE) | 18,934 μm² | 1.57 ns: IR → register read → 32-bit `mul` |
| Lab 09 (XDOT4) | 15,067 μm² (+4.1%) | 19,815 μm² (+4.7%) | 1.59 ns: 같은 `mul` 경로; XDOT4를 지나는 가장 긴 경로 1.41 ns |

이 CPU에서는 기존 32×32 곱셈기가 이미 가장 긴 경로이므로 8×8 곱셈 4개와 덧셈 트리인
XDOT4가 clock을 거의 늘리지 않습니다(약 +1%). XDOT4를 쓰는 kernel은 4.9배 빨라지고,
쓰지 않는 프로그램은 면적 4% 정도와 그만큼의 미세한 clock 영향만 부담합니다. 두 설계
모두 latch 0개, combinational loop 0개이며 Formality RTL↔gate 등가 검증을 통과했습니다.
수치의 출처는 [확장 검증 기록](../provenance/labs-09-10-extensions.json)에 있습니다.

## Lab 10

[Coprocessor 인터페이스로 확장하기](course/10-coprocessor.md). Lab 09와 같은
`dot.c`를 사용합니다.

| 단계 | 명령 | 예상 결과 |
| --- | --- | --- |
| 3. TODO 전 | `make lab10-init`, `make compare SOURCE=student/dot.c EXT=xacc RTL_DIR=$PWD/student/lab10/rtl` | `HW FAIL`, `trap: cause=2 … value=0x0000002b` (`xacc.clr` reject) |
| 4. TODO 4개 완료 | 위 명령 | `COMPARE PASS`, ROI 3,358 cycles · 1,556 retired |
| 5. 검사 | `make lab10-check` | `EXT-TEST PASS: 16/16 cases`, `REGRESSION PASS: 17/17 cases` |
| 6. 관찰 | `make view … TRACE_SYMBOL=dot_kernel` | `xacc.dot4`: `XIF REQ` 1 cycle + `XIF WAIT` (latency 1: 1 cycle, 4: 4 cycle) |
| 7. 비교 | `make ext-compare` | `EXT-COMPARE PASS`, 모든 실행의 정답 동일 |

`make ext-compare`의 참고 결과 (fast memory):

| 구현 | ROI cycles | ROI retired | 소프트웨어 대비 |
| --- | ---: | ---: | ---: |
| 소프트웨어 (기본·Lab 09·Lab 10 CPU 모두) | 16,413 | 12,309 | 1.00× |
| XDOT4 in EX (Lab 09) | 3,356 | 1,812 | 4.89× |
| XACC latency 1 | 3,358 | 1,556 | 4.89× |
| XACC latency 2 | 3,616 | 1,556 | 4.54× |
| XACC latency 4 | 4,132 | 1,556 | 3.97× |
| XACC latency 8 | 5,164 | 1,556 | 3.18× |
| XACC latency 16 | 7,228 | 1,556 | 2.27× |

XACC는 word마다 `add` 하나를 없애지만 handshake 때문에 `xacc.dot4`가 2 cycle이 되어
latency 1에서 XDOT4와 비깁니다. latency가 1 늘 때마다 정확히 258 cycle이 늘어납니다
(`xacc.dot4` 256번 + `xacc.clr` + `xacc.rd`). `MEMORY=stress`에서는 instruction fetch가
병목이 되어 latency가 숨습니다: XACC latency 1과 4가 모두 10,409 cycle, XDOT4는
11,689, 소프트웨어는 68,014 cycle로, 명령어가 하나 적은 XACC가 더 빠릅니다.

**구현 비용 (교수자 합성 참고값, 조건은 Lab 09와 같음).**

| 항목 | 값 |
| --- | --- |
| 전체 면적 @20 ns | 15,547 μm² (33.2 kGE, 기본 대비 +7.4%) |
| 그중 core / coprocessor | 14,538 μm² (+0.4%, XIF 제어) / 1,007 μm² |
| 레지스터 | 2,242개 (+105: `acc`, 피연산자, latency counter, 상태) |
| 면적 @1.0 ns | 19,801 μm² (core 18,624 + coprocessor 1,133) |
| 가장 긴 register 간 경로 @1.0 ns | 1.61 ns (IR → frontend next-PC; 세 설계 1.57–1.61 ns는 합성 편차 수준) |

Core에는 곱셈기가 추가되지 않고 XIF 제어만 늘어납니다. 대신 private state와 handshake
cycle, 그리고 그 state를 누가 저장·복구할지라는 시스템 문제가 생깁니다. latch 0개,
combinational loop 0개, Formality 등가 검증 통과는 Lab 09와 같습니다.

## Lab 11

[논리 합성과 합성 후 점검](course/11-synthesis.md). 실습 서버의 Design Compiler
W-2024.09-SP3과 Synopsys SAED32 교육용 라이브러리(`saed32rvt`; setup·면적은
SS 0.95 V 125 °C, hold는 FF 1.16 V −40 °C)로 얻은 값입니다. 1 GE = `NAND2X1_RVT`
2.54144 μm². wire-load model을 쓰는 배치·배선 전 논리 합성 결과이며 signoff가 아닙니다.

| 단계 | 명령 | 예상 결과 |
| --- | --- | --- |
| 2. 2.0 ns 합성 | `make synth` | 3,896.8 μm² = 1.53 kGE, flip-flop 98, latch 0, loop 0, setup WNS +0.002 ns, hold WNS +0.060 ns |
| 3. 너무 빠른 clock | `make synth PERIOD=1.5` | WNS −0.386 ns, TNS −8.68 ns, 26개 endpoint 위반. netlist는 그래도 생성됨 |
| 3. 주기 탐색 | `PERIOD=1.9`, `1.8`, `1.7` | WNS −0.003 / −0.063 / −0.193 ns, 면적 1.59 / 1.60 / 1.50 kGE. pipeline 없이 만족하는 가장 짧은 주기는 2.0 ns |
| 4. pipeline | `make synth PARAM=PIPELINE=1 PERIOD=1.5` | 5,651.9 μm² = 2.22 kGE, flip-flop 164, WNS +0.001 ns |
| 5. latch (의도된 실패) | `make synth DESIGN=dot4_mac_latch` | `CHECK FAILED: 32 latch(es) inferred from RTL, 32 in the netlist` |
| 5. 수정본 | `make synth SRC=student/dot4_mac_latch_fixed.sv` | latch 0, flip-flop 98 |
| 6. loop (의도된 실패) | `make synth DESIGN=dot4_mac_loop` | `CHECK FAILED`: RTL loop path 63개, netlist 82개, timing arc 32개 disable; WNS +0.708 ns |
| 7. CPU | `make synth DESIGN=cpu` | 54,663 μm² = 21.51 kGE, flip-flop 2,137, WNS 0.000 ns; 가장 긴 경로는 `insn_pipe_r_reg[5]` → output port `drain_done_o` (출력 예산 30 %) |

면적은 주기에 대해 단조롭지 않습니다. 1.9·1.8 ns에서는 빠른 셀과 buffer 때문에 약 4 %
커지지만, 맞출 수 없는 1.7·1.5 ns에서는 오히려 작습니다. DC의 최적화는 heuristic이고,
timing을 맞추지 못한 run의 면적은 비교 기준이 되지 못합니다.

2.0 ns의 가장 긴 경로는 `a0_reg[31]`에서 곱셈기(full adder 사슬)와 덧셈 트리를 지나
`acc_reg[16]`까지 1.85 ns이고, clock uncertainty 0.10 ns와 setup time 0.05 ns를 빼면
slack이 0입니다. latch 변형은 `acc_next`를 만드는 `always_comb`에 마지막 `else`가 없어
`acc` 32 bit마다 latch가 생깁니다. loop 변형은 `acc_sum` 식에서 `acc` 대신 `acc_next`를
써서 생긴 combinational loop입니다. DC가 loop를 끊으려고 timing arc를 disable했기 때문에
WNS가 정상 설계보다 좋아 보이며, 이 timing 값은 의미가 없습니다.

| CPU @4.5 ns (교수자 풀이로 합성) | 면적 | 기본 대비 | flip-flop | WNS |
| --- | ---: | ---: | ---: | ---: |
| 기본 (`cpu`) | 21.51 kGE | — | 2,137 | 0.000 ns |
| Lab 09 (XDOT4) | 22.28 kGE | +3.6% | 2,137 | 0.000 ns |
| Lab 10 (XACC) | 22.95 kGE | +6.7% | 2,242 | 0.000 ns |

Lab 10의 flip-flop 105개 증가는 coprocessor의 `acc`, 피연산자, latency counter와 상태입니다.
자신의 풀이로 합성한 값은 조금 다를 수 있습니다.

## Lab 12

[Netlist가 RTL과 같음을 증명하기](course/12-formality.md). Formality W-2024.09-SP2.

| 단계 | 명령 | 예상 결과 |
| --- | --- | --- |
| 1. 등가 검증 | `make formal` | `SUCCEEDED`, passing 130 (output port 32 + flip-flop 98), 몇 초 |
| 2. SVF 없이 (의도된 관찰) | `make formal NO_SVF=1` | 2분 제한에서 중단: passing 102, unverified 28, `NOT PROVEN EQUIVALENT` |
| 3. 변경된 RTL (의도된 실패) | `make formal REF=synth/designs/dot4_mac/bugs/dot4_mac_eco.sv` | 몇 초 안에 `FAILED`: failing 32 (`acc_reg` 전 bit), passing 90, compare point 122 |
| 4. CPU | `make formal DESIGN=cpu` | `SUCCEEDED`, passing 2,381, unmatched 32 |
| 4. Lab 09 / 10 CPU | `DESIGN=lab09`, `DESIGN=lab10` | `SUCCEEDED`, passing 2,381 / 2,486 |
| 5. clock gating | `make formal GATE_CLOCK=1` | `SUCCEEDED`, passing 130, unmatched 2 (`LATCG`) |

SVF가 없으면 unverified 28개는 `acc_reg[31:4]`입니다. cone에 곱셈기 4개와 덧셈 트리가
있어 guidance 없이는 2분 안에 증명하지 못합니다. 3단계의 정답: 변경된 RTL에서는 lane 3이
`b`의 byte 3 대신 byte 2(`b0[23:16]`)를 곱합니다. 그래서 `b0_reg[31:24]`는 아무것도
구동하지 않아 compare point에서 빠지고(130 → 122), `analyze.rpt`는 `b0_reg[24]`…`[31]`을
netlist의 cone에만 있는 입력으로 보고합니다. CPU의 unmatched 32개는 register file의
`rf_reg[0]`, 즉 항상 0인 x0입니다. DC가 상수 register로 제거했고 Formality는 이를 상수
(`LAT0X`)로 확인하므로 판정에 영향이 없습니다.

## Lab 13

[Gate-level 전력 추정](course/13-power.md). PrimePower W-2024.09-SP4
(`saed32rvt_ss0p95v125c`), Verilator 5.028 zero-delay gate-level simulation,
측정 구간 2,000 cycle @2.0 ns입니다.

| 단계 | 명령 | 예상 결과 |
| --- | --- | --- |
| 1. gate-level simulation | `make gatesim` | RTL·gate checksum `0x9d4b5097` 일치 (final `acc` `0xfffdcb64`); VCD 5.0 MB, SAIF 0.2 MB. SAIF `DURATION 4000000`, `clk` TC 4,000 (cycle당 2회), `acc\[16\]` TC 239 (cycle당 0.12회), SP 0.53 |
| 2. SAIF | `make power` | 1.3150 mW = internal 0.9018 + switching 0.2036 + leakage 0.2096 mW; annotation 1562/1562 (100%); 2.630 pJ/연산 |
| 3. VCD | `make power ACTIVITY=vcd` | SAIF와 같은 1.3150 mW |
| 3. vectorless | `make power ACTIVITY=vectorless` | 0.7103 mW (annotation 0%, 실제의 54 %); `TOGGLE_RATE=0.5`이면 1.0321 mW. 입력 추정을 올려도 실제의 78 %에 그침 |
| 4. 시간 기반 | `make power ACTIVITY=vcd TIME_BASED=1` | 평균 1.3438 mW, peak 1.5810 mW (3,967 ns) |

| Stimulus | Total (mW) | Internal | Switching | Leakage | 연산 | pJ/연산 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 1.3150 | 0.9018 | 0.2036 | 0.2096 | 2,000 | 2.630 |
| sparse | 0.6342 | 0.3879 | 0.0370 | 0.2092 | 258 | 9.832 |
| zero | 0.4629 | 0.2779 | 0.0000 | 0.1850 | 2,000 | 0.926 |

`zero`의 dynamic power는 clock을 받는 flip-flop 98개의 내부 전력입니다. leakage는 각 cell의
입력 상태에 따라 다른데, `zero`에서는 datapath의 값이 한 상태로 고정되어 random일 때의
평균과 다른(여기서는 더 낮은) leakage가 됩니다. `sparse`는 idle cycle에도 clock과 leakage 비용을 내므로
연산당 에너지가 random의 약 3.7배입니다.

| | 기본 | `GATE_CLOCK=1` |
| --- | ---: | ---: |
| 면적 | 3,896.8 μm² (1.53 kGE) | 3,301.6 μm² (1.30 kGE) |
| 전력, sparse | 0.6342 mW (9.832 pJ/연산) | 0.3447 mW (−46%, 5.344 pJ/연산) |
| 전력, random | 1.3150 mW (2.630 pJ/연산) | 1.2304 mW (−6%, 2.461 pJ/연산) |

clock gating cell은 2개입니다. 하나는 `in_valid`로 `a0`/`b0` 64 bit를, 다른 하나는
`acc` 32 bit를 gating합니다. enable mux가 사라지므로 면적도 줄어듭니다. random에서는
거의 매 cycle enable이 1이라 절감이 작습니다. `PIPELINE=1` @1.5 ns는 2.2794 mW, 연산당
3.42 pJ로 2.0 ns 설계(2.63 pJ)보다 연산당 에너지가 큽니다. flip-flop 66개가 늘고 clock이
빨라졌기 때문입니다. 이 수치는 배선, clock tree, glitch를 포함하지 않습니다.

## 측정 환경과 재현

기준은 `ant_j0` / `EARLY_JAL_EN=0` / Q0 / `ii1` adapter입니다.
실제 소스 SHA-256은 다음과 같습니다.

`35558e91c602324ddf5b2ab8de893bc0baead18cc9a82c3c336e16c6b3213dd8`

[현재 실행 기록](reference-results.json)에 각 단계의 실제 ELF, 판정, 명령과
ROI/CSR/retirement 값이 들어 있습니다. [화면 캡처 provenance](screenshots/provenance.json)는
각 PNG를 실제 HTML·result/ELF/trace hash와 연결합니다. 화면을 위해 과거 teaching-core
PNG를 재사용하거나 수치를 그려 넣지 않았습니다. 의도된 실패는 정상 PASS와 구분합니다.

공개 실습 검증은 [현재 검증 기록](current-validation.md)을 참고하세요. 실제 실행 도구는
Python 3.11.13, RISC-V GCC 15.2.0, Spike 1.1.1-dev, Verilator 5.028이며,
정확한 도구·설정 hash는 실행 기록에 보존했습니다. 현재 source와 preset으로 실제 합성과
Formality도 다시 수행했으며 [별도 증빙](../provenance/p1-rtl-gate-equivalence.json)에
latch/loop 검사, netlist/SVF, 도구와 라이브러리 identity를 보관합니다.
이는 배치·배선 후 timing 또는 tapeout signoff를 뜻하지 않습니다.

[전체 실습 순서로 돌아가기](course/index.md).
