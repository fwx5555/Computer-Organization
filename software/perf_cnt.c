#include "perf_cnt.h"

unsigned long _get_inst()      { return *((volatile unsigned int *)0x60010008); }
unsigned long _get_nop()       { return *((volatile unsigned int *)0x60011000); }
unsigned long _get_mem_read()  { return *((volatile unsigned int *)0x60011008); }
unsigned long _get_mem_write() { return *((volatile unsigned int *)0x60012000); }
unsigned long _get_branch()    { return *((volatile unsigned int *)0x60012008); }
unsigned long _get_br_taken()  { return *((volatile unsigned int *)0x60013000); }
unsigned long _get_jump()      { return *((volatile unsigned int *)0x60013008); }
unsigned long _get_iw_delay()  { return *((volatile unsigned int *)0x60014000); }
unsigned long _get_ld_delay()  { return *((volatile unsigned int *)0x60014008); }
unsigned long _get_st_delay()  { return *((volatile unsigned int *)0x60015000); }
unsigned long _get_rdw_delay() { return *((volatile unsigned int *)0x60015008); }
unsigned long _uptime() {return *((volatile unsigned int *)0x60010000);}

void bench_prepare(Result *res) {
  res->msec = _uptime();
  res->cycle_cnt        = _uptime();
  res->inst_cnt         = _get_inst();
  res->nop_cnt          = _get_nop();
  res->mem_read_cnt     = _get_mem_read();
  res->mem_write_cnt    = _get_mem_write();
  res->branch_cnt       = _get_branch();
  res->branch_taken_cnt = _get_br_taken();
  res->jump_cnt         = _get_jump();
  res->iw_delay_cnt     = _get_iw_delay();
  res->ld_delay_cnt     = _get_ld_delay();
  res->st_delay_cnt     = _get_st_delay();
  res->rdw_delay_cnt    = _get_rdw_delay();
}
void bench_done(Result *res) {
  res->msec = _uptime() - res->msec;
  res->cycle_cnt        = _uptime()        - res->cycle_cnt;
  res->inst_cnt         = _get_inst()      - res->inst_cnt;
  res->nop_cnt          = _get_nop()       - res->nop_cnt;
  res->mem_read_cnt     = _get_mem_read()  - res->mem_read_cnt;
  res->mem_write_cnt    = _get_mem_write() - res->mem_write_cnt;
  res->branch_cnt       = _get_branch()    - res->branch_cnt;
  res->branch_taken_cnt = _get_br_taken()  - res->branch_taken_cnt;
  res->jump_cnt         = _get_jump()      - res->jump_cnt;
  res->iw_delay_cnt     = _get_iw_delay()  - res->iw_delay_cnt;
  res->ld_delay_cnt     = _get_ld_delay()  - res->ld_delay_cnt;
  res->st_delay_cnt     = _get_st_delay()  - res->st_delay_cnt;
  res->rdw_delay_cnt    = _get_rdw_delay() - res->rdw_delay_cnt;
	}