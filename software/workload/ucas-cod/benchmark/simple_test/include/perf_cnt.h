
#ifndef __PERF_CNT__
#define __PERF_CNT__

#ifdef __cplusplus
extern "C" {
#endif

typedef struct Result {
	int pass;
	unsigned long msec;
	unsigned long cycle_cnt;
	unsigned long inst_cnt;
	unsigned long nop_cnt;
	unsigned long mem_read_cnt;
	unsigned long mem_write_cnt;
	unsigned long branch_cnt;
	unsigned long branch_taken_cnt;
	unsigned long jump_cnt;
	unsigned long iw_delay_cnt;
	unsigned long ld_delay_cnt;
	unsigned long st_delay_cnt;
	unsigned long rdw_delay_cnt;
} Result;

void bench_prepare(Result *res);
void bench_done(Result *res);

#ifdef __cplusplus
}
#endif

#endif

