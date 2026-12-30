#include "printf.h"
#include "trap.h"
#include "mul.h"
#include "div.h"
#include "perf_cnt.h"

#define FRAC_BIT 10

#define RD_ADDR 135106448
#define RD_SIZE_D0 1
#define RD_SIZE_D1 1
#define RD_SIZE_D2 28
#define RD_SIZE_D3 28

#define WEIGHT_ADDR 134217728
#define WEIGHT_SIZE_D0 20
#define WEIGHT_SIZE_D1 1
#define WEIGHT_SIZE_D2 5
#define WEIGHT_SIZE_D3 5

#define WR_ADDR 135108240
#define WR_SIZE_D0 1
#define WR_SIZE_D1 20
#define WR_SIZE_D2 12
#define WR_SIZE_D3 12

#define KERN_ATTR_CONV_PAD 0
#define KERN_ATTR_CONV_STRIDE 1
#define KERN_ATTR_POOL_PAD 0
#define KERN_ATTR_POOL_KERN_SIZE 2
#define KERN_ATTR_POOL_STRIDE 2

//MMIO register address of DNN accelerator
#define GPIO_START_ADDR    0x60030000
#define GPIO_DONE_ADDR     0x60030008

struct size_vec4
{
	unsigned d0;
	unsigned d1;
	unsigned d2;
	unsigned d3;
};

struct mem_addr
{
	unsigned rd_addr;
	unsigned weight_addr;
	unsigned wr_addr;
};

int mul(short a, short b)
{
#ifndef USE_MUL
	int ans = mul_ll(a, b);
#else
	int ans = a * b;
#endif
	return ans;
}

struct mem_addr addr = {RD_ADDR, WEIGHT_ADDR, WR_ADDR};
struct size_vec4 rd_size = {RD_SIZE_D0, RD_SIZE_D1, RD_SIZE_D2, RD_SIZE_D3};
struct size_vec4 wr_size = {WR_SIZE_D0, WR_SIZE_D1, WR_SIZE_D2, WR_SIZE_D3};
struct size_vec4 weight_size = {WEIGHT_SIZE_D0, WEIGHT_SIZE_D1, WEIGHT_SIZE_D2, WEIGHT_SIZE_D3};

struct size_vec4 conv_size;

extern char _binary_data_result_bin_start[];
extern char _binary_data_result_bin_size[];

void convolution()
{
	short *in = (short *)addr.rd_addr;
	short *weight = (short *)addr.weight_addr;
	short *out = (short *)addr.wr_addr;

	unsigned output_offset = 0;
	unsigned input_offset = 0;

	unsigned input_fm_w = rd_size.d3;
	unsigned input_fm_h = rd_size.d2;

	unsigned pad = KERN_ATTR_CONV_PAD;
	unsigned pad_len = pad << 1;

	unsigned conv_out_w = rd_size.d3 - weight_size.d3 + pad_len;
	unsigned conv_out_h = rd_size.d2 - weight_size.d2 + pad_len;

	unsigned stride = KERN_ATTR_CONV_STRIDE;

	conv_out_w = div(conv_out_w, stride);
	conv_out_h = div(conv_out_h, stride);

	conv_out_w++;
	conv_out_h++;

	conv_size.d0 = wr_size.d0;
	conv_size.d1 = wr_size.d1;
	conv_size.d2 = conv_out_h;
	conv_size.d3 = conv_out_w;

	//TODO: Please add your implementation here
	// 遍历输出特征图通道数，高度，宽度
	for (unsigned oc = 0; oc < conv_size.d1; oc++) {
		for (unsigned oh = 0; oh < conv_size.d2; oh++) {
			for (unsigned ow = 0; ow < conv_size.d3; ow++) {
				
				int sum = 0; //32
				//每个卷积核占用的内存长度（输入通道数宽高）
				unsigned weight_per_kernel = 1 + rd_size.d1 * weight_size.d2 * weight_size.d3;
				
				// 遍历输入通道
				for (unsigned ic = 0; ic < rd_size.d1; ic++) {
					if (ic == 0) {
						// Bias,16转32，左10,20小数
						sum += ((int)weight[oc * weight_per_kernel]) << FRAC_BIT; 
					}

					input_offset = ic * (input_fm_h * input_fm_w);
					//遍历卷积核感受野
					for (unsigned kh = 0; kh < weight_size.d2; kh++) {
						for (unsigned kw = 0; kw < weight_size.d3; kw++) {
							//计算卷积核当前点映射到输入原图上的坐标
							int ih = oh * stride - pad + kh;
							int iw = ow * stride - pad + kw;
							//坐标在原图范围
							if (ih >= 0 && ih < input_fm_h && iw >= 0 && iw < input_fm_w) {
								//权重内存地址，当前通道基址，bias，前置通道偏移，行列
								unsigned w_idx = oc * weight_per_kernel + 1 + 
												 ic * (weight_size.d2 * weight_size.d3) + 
												 kh * weight_size.d3 + kw;
								//输入内存地址，基，行列
								unsigned in_idx = input_offset + ih * input_fm_w + iw;
								
								//32位全精度累加,1,5,10,,20
								sum += mul(in[in_idx], weight[w_idx]); 
							}
						}
					}
				}
				
				//右10,20小变10小，32截断高16位变short
				out[output_offset++] = (short)(sum >> FRAC_BIT);
			}
		}
	}
					
		}
	
		
	


void pooling()
{
	short *out = (short *)addr.wr_addr;

	unsigned output_offset = 0;
	unsigned input_offset = 0;

	unsigned input_fm_w = conv_size.d3;
	unsigned input_fm_h = conv_size.d2;

	unsigned pad = KERN_ATTR_POOL_PAD;
	unsigned pad_len = pad << 1;

	unsigned pad_w_test = conv_size.d3 - KERN_ATTR_POOL_KERN_SIZE;
	unsigned pad_h_test = conv_size.d2 - KERN_ATTR_POOL_KERN_SIZE;

	unsigned pool_out_w = pad_w_test + pad_len;
	unsigned pool_out_h = pad_h_test + pad_len;

	unsigned stride = KERN_ATTR_POOL_STRIDE;

	unsigned pad_w_test_remain = pad_w_test - mul(div(pad_w_test, stride), stride);
	unsigned pad_h_test_remain = pad_h_test - mul(div(pad_h_test, stride), stride);

	pool_out_w = div(pool_out_w, stride);
	pool_out_h = div(pool_out_h, stride);
	pool_out_w++;
	pool_out_h++;

	if ((!pad) && (pad_w_test_remain || pad_h_test_remain))
	{
		pool_out_w++;
		pool_out_h++;
	}

	//TODO: Please add your implementation here
	// 遍历特征图通道，池化后高宽
	for (unsigned c = 0; c < conv_size.d1; c++) {
		for (unsigned ph = 0; ph < pool_out_h; ph++) {
			for (unsigned pw = 0; pw < pool_out_w; pw++) {
				
				int max_val = -32768; // short 类型的最小值
				
				//第c个通道消除未使用警告
				input_offset = c * (input_fm_h * input_fm_w);
				
				for (unsigned kh = 0; kh < KERN_ATTR_POOL_KERN_SIZE; kh++) {
					for (unsigned kw = 0; kw < KERN_ATTR_POOL_KERN_SIZE; kw++) {
						//映射到上一层，卷积输出图(池化的输入图)坐标
						int ih = ph * stride - pad + kh;
						int iw = pw * stride - pad + kw;
						
						if (ih >= 0 && ih < input_fm_h && iw >= 0 && iw < input_fm_w) {
							// 池化是对卷积结果(out)进行操作
							unsigned in_idx = input_offset + ih * input_fm_w + iw;
							int val = out[in_idx]; //输入数据是卷积的输出数据
							//读到的值大，就更新max
							if (val > max_val) {
								max_val = val;
							}
						}
					}
				}
				//写入2×2窗口找到的最大值并自增指针
				out[output_offset++] = (short)max_val;
			}
		}
	}
	}


#ifdef USE_HW_ACCEL
void launch_hw_accel()
{
	volatile int* gpio_start = (void*)(GPIO_START_ADDR);
	volatile int* gpio_done = (void*)(GPIO_DONE_ADDR);

	//TODO: Please add your implementation here
	//启动加速器
	*gpio_start = 1;

	// 轮询DONE寄存器，等待第 0 位被硬件拉高
	while ((*gpio_done & 0x1) == 0) {
		// 空循环，等待硬件计算完毕
	}
}
#endif

int comparing()
{
	char *out = (char *)addr.wr_addr;
	char *result = (char *)_binary_data_result_bin_start;

#ifdef USE_HW_ACCEL
	int count = (int)_binary_data_result_bin_size + 
		    (16 - WR_SIZE_D3) * 2 * WR_SIZE_D2 * WR_SIZE_D1;
#else
	int count = (int)_binary_data_result_bin_size;
#endif

	for (int i = 0, j = 0; i < count; i++)
	{
#ifdef USE_HW_ACCEL
		int alignment = i & 0x0000001f;
		if (alignment >= (WR_SIZE_D3 << 1))
			continue;
#endif
		if (*(out + i) != *(result + j))
		{
			printf("Failed! at address %x and %x with data %x and %x\n", out + i, result + j, *(out + i), *(result + j));
			return 1;
		}
		j++;
	}

	printf("Passed!\n");
	return 0;
}

int main()
{
	// 声明性能计数器结果对象并读取初值
	Result res;
	res.msec = 0;
	bench_prepare(&res);

#ifdef USE_HW_ACCEL
	printf("Launching task...\n");
	launch_hw_accel();
#else
	printf("starting convolution\n");
	convolution();
	printf("starting pooling\n");
	pooling();
#endif
	//停止计数，并打印出核心算法耗费的总周期数
	bench_done(&res);
	printf("total cycle %d\n", res.cycle_cnt); //使用 cycle_cnt 打印总周期

	int result = comparing();
	printf("benchmark finished\n");

	if (result == 0) {
		hit_good_trap();
	} else {
		nemu_assert(0);
	}

	return 0;
}
