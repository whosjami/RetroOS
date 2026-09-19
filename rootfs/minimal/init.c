/* Minimal no-libc init for the N94 Linux bring-up image. */
typedef unsigned int u32;

#define SYS_read        3
#define SYS_write       4
#define SYS_open        5
#define SYS_close       6
#define SYS_mount       21
#define SYS_sync        36
#define SYS_mkdir       39
#define SYS_dup2        63
#define SYS_reboot      88
#define SYS_nanosleep   162
#define SYS_mmap2       192

#define O_RDONLY        0
#define O_WRONLY        1
#define O_RDWR          2
#define PROT_RW         3
#define MAP_SHARED      1

static long sc1(long n, long a)
{
	register long r0 asm("r0") = a;
	register long r7 asm("r7") = n;
	asm volatile("svc 0" : "+r"(r0) : "r"(r7) : "memory");
	return r0;
}

static long sc2(long n, long a, long b)
{
	register long r0 asm("r0") = a;
	register long r1 asm("r1") = b;
	register long r7 asm("r7") = n;
	asm volatile("svc 0" : "+r"(r0) : "r"(r1), "r"(r7) : "memory");
	return r0;
}

static long sc3(long n, long a, long b, long c)
{
	register long r0 asm("r0") = a;
	register long r1 asm("r1") = b;
	register long r2 asm("r2") = c;
	register long r7 asm("r7") = n;
	asm volatile("svc 0" : "+r"(r0) : "r"(r1), "r"(r2), "r"(r7) : "memory");
	return r0;
}

static long sc5(long n, long a, long b, long c, long d, long e)
{
	register long r0 asm("r0") = a;
	register long r1 asm("r1") = b;
	register long r2 asm("r2") = c;
	register long r3 asm("r3") = d;
	register long r4 asm("r4") = e;
	register long r7 asm("r7") = n;
	asm volatile("svc 0" : "+r"(r0) : "r"(r1), "r"(r2), "r"(r3),
		     "r"(r4), "r"(r7) : "memory");
	return r0;
}

static long sc6(long n, long a, long b, long c, long d, long e, long f)
{
	register long r0 asm("r0") = a;
	register long r1 asm("r1") = b;
	register long r2 asm("r2") = c;
	register long r3 asm("r3") = d;
	register long r4 asm("r4") = e;
	register long r5 asm("r5") = f;
	register long r7 asm("r7") = n;
	asm volatile("svc 0" : "+r"(r0) : "r"(r1), "r"(r2), "r"(r3),
		     "r"(r4), "r"(r5), "r"(r7) : "memory");
	return r0;
}

#define FB_W 640
#define FB_H 960
#define FB_STRIDE 640

static u32 *desktop_fb;
static void kmsg(const char *s);

static void rect(int x, int y, int w, int h, u32 color)
{
	int xx, yy;

	if (x < 0) { w += x; x = 0; }
	if (y < 0) { h += y; y = 0; }
	if (x + w > FB_W) w = FB_W - x;
	if (y + h > FB_H) h = FB_H - y;
	for (yy = y; yy < y + h; yy++)
		for (xx = x; xx < x + w; xx++)
			desktop_fb[yy * FB_STRIDE + xx] = color;
}

static const char *glyph(char c)
{
	switch (c) {
	case 'A': return "01110100011000111111100011000110001";
	case 'D': return "11110100011000110001100011000111110";
	case 'E': return "11111100001000011110100001000011111";
	case 'I': return "11111001000010000100001000010011111";
	case 'L': return "10000100001000010000100001000011111";
	case 'M': return "10001110111010110101100011000110001";
	case 'N': return "10001110011010110011100011000110001";
	case 'O': return "01110100011000110001100011000101110";
	case 'R': return "11110100011000111110101001001010001";
	case 'S': return "01111100001000001110000010000111110";
	case 'T': return "11111001000010000100001000010000100";
	case 'U': return "10001100011000110001100011000101110";
	case 'X': return "10001100010101000100010101000110001";
	case '9': return "01110100011000101111000010000101110";
	case '4': return "10001100011000111111000010000100001";
	case '0': return "01110100011001110101110011000101110";
	case '1': return "00100011000010000100001000010001110";
	case '2': return "01110100010000100010001000100011111";
	case '3': return "11110000010000101110000010000111110";
	case ':': return "00000001000010000000001000010000000";
	default:  return "00000000000000000000000000000000000";
	}
}

static void text(int x, int y, const char *s, int scale, u32 color)
{
	int row, col;
	const char *g;

	while (*s) {
		g = glyph(*s++);
		for (row = 0; row < 7; row++)
			for (col = 0; col < 5; col++)
				if (g[row * 5 + col] == '1')
					rect(x + col * scale, y + row * scale,
					     scale, scale, color);
		x += 6 * scale;
	}
}

static void window(int x, int y, int w, int h, const char *title, u32 accent)
{
	rect(x + 8, y + 10, w, h, 0x00203038);
	rect(x, y, w, h, 0x00e8edf2);
	rect(x, y, w, 42, accent);
	rect(x + w - 31, y + 13, 16, 16, 0x00ff5f57);
	text(x + 16, y + 12, title, 3, 0x00ffffff);
}

static void draw_desktop(unsigned tick)
{
	int moving_x = 38 + (int)(tick % 80);
	char clock[] = "00:00";

	clock[1] = '0' + ((tick / 60) % 10);
	clock[3] = '0' + ((tick / 10) % 6);
	clock[4] = '0' + (tick % 10);
	rect(0, 0, FB_W, FB_H, 0x00112238);
	rect(0, 0, FB_W, 58, 0x00202838);
	text(20, 15, "N94 LINUX", 4, 0x00f3f6fa);
	text(468, 15, clock, 4, 0x007ee787);
	window(54, 104, 530, 330, "TERMINAL", 0x003a78c2);
	rect(78, 176, 370, 12, 0x00212a33);
	rect(78, 208, 290, 12, 0x00212a33);
	rect(78, 240, 410, 12, 0x00212a33);
	text(78, 300, "N94", 5, 0x003a78c2);
	window(moving_x, 482, 500, 270, "SYSTEM", 0x00752f8a);
	rect(moving_x + 28, 552, 118, 118, 0x003a78c2);
	rect(moving_x + 170, 552, 280, 20, 0x00c2cad3);
	rect(moving_x + 170, 592, 220, 20, 0x00c2cad3);
	rect(54, 860, 532, 70, 0x00303a49);
	rect(82, 875, 42, 42, 0x003a78c2);
	rect(150, 875, 42, 42, 0x00752f8a);
	rect(218, 875, 42, 42, 0x00d29922);
	rect(286, 875, 42, 42, 0x00cf222e);
	text(376, 883, "DESKTOP", 3, 0x00ffffff);
}

static void graphical_shell(void)
{
	struct { long sec; long nsec; } frame = { 1, 0 };
	long fd;
	long map;
	unsigned tick = 0;

	fd = sc3(SYS_open, (long)"/dev/fb0", O_RDWR, 0);
	if (fd < 0) {
		kmsg("<0>N94 DESKTOP ERROR: /dev/fb0 unavailable\n");
		return;
	}
	map = sc6(SYS_mmap2, 0, FB_W * FB_H * 4, PROT_RW, MAP_SHARED, fd, 0);
	if (map < 0 && map > -4096) {
		kmsg("<0>N94 DESKTOP ERROR: framebuffer mmap failed\n");
		sc1(SYS_close, fd);
		return;
	}
	desktop_fb = (u32 *)map;
	kmsg("<0>N94 DESKTOP STARTED: framebuffer window manager active\n");
	for (;;) {
		draw_desktop(tick++);
		sc2(SYS_nanosleep, (long)&frame, 0);
	}
}

static unsigned slen(const char *s)
{
	unsigned n = 0;
	while (s[n])
		n++;
	return n;
}

static int same(const char *a, const char *b)
{
	while (*a && *a == *b) {
		a++;
		b++;
	}
	return *a == *b;
}

static void outfd(int fd, const char *s)
{
	sc3(SYS_write, fd, (long)s, slen(s));
}

static void kmsg(const char *s)
{
	long fd = sc3(SYS_open, (long)"/dev/kmsg", O_WRONLY, 0);
	if (fd >= 0) {
		outfd((int)fd, s);
		sc1(SYS_close, fd);
	}
}

static void cat(const char *path)
{
	char buf[512];
	long fd = sc3(SYS_open, (long)path, O_RDONLY, 0);
	long n;

	if (fd < 0) {
		outfd(1, "open failed\n");
		return;
	}
	while ((n = sc3(SYS_read, fd, (long)buf, sizeof(buf))) > 0)
		sc3(SYS_write, 1, (long)buf, n);
	sc1(SYS_close, fd);
}

static void shell(void)
{
	char line[64];
	unsigned used;
	long n;

	for (;;) {
		outfd(1, "n94# ");
		used = 0;
		while (used + 1 < sizeof(line)) {
			n = sc3(SYS_read, 0, (long)&line[used], 1);
			if (n != 1)
				break;
			if (line[used] == '\r' || line[used] == '\n')
				break;
			used++;
		}
		line[used] = 0;
		outfd(1, "\n");

		if (!used || same(line, "help"))
			outfd(1, "help version cpuinfo meminfo cmdline interrupts iomem reboot poweroff\n");
		else if (same(line, "version"))
			cat("/proc/version");
		else if (same(line, "cpuinfo"))
			cat("/proc/cpuinfo");
		else if (same(line, "meminfo"))
			cat("/proc/meminfo");
		else if (same(line, "cmdline"))
			cat("/proc/cmdline");
		else if (same(line, "interrupts"))
			cat("/proc/interrupts");
		else if (same(line, "iomem"))
			cat("/proc/iomem");
		else if (same(line, "reboot")) {
			sc1(SYS_sync, 0);
			sc5(SYS_reboot, 0xfee1dead, 0x28121969, 0x01234567, 0, 0);
		} else if (same(line, "poweroff")) {
			sc1(SYS_sync, 0);
			sc5(SYS_reboot, 0xfee1dead, 0x28121969, 0x4321fedc, 0, 0);
		} else {
			outfd(1, "unknown command\n");
		}
	}
}

void _start(void)
{
	struct {
		long sec;
		long nsec;
	} pause = { 1, 0 };
	long con;

	sc2(SYS_mkdir, (long)"/dev", 0755);
	sc2(SYS_mkdir, (long)"/proc", 0555);
	sc2(SYS_mkdir, (long)"/sys", 0555);
	sc5(SYS_mount, (long)"devtmpfs", (long)"/dev", (long)"devtmpfs", 0, 0);
	sc5(SYS_mount, (long)"proc", (long)"/proc", (long)"proc", 0, 0);
	sc5(SYS_mount, (long)"sysfs", (long)"/sys", (long)"sysfs", 0, 0);

	con = sc3(SYS_open, (long)"/dev/console", O_RDWR, 0);
	if (con >= 0) {
		sc2(SYS_dup2, con, 0);
		sc2(SYS_dup2, con, 1);
		sc2(SYS_dup2, con, 2);
		if (con > 2)
			sc1(SYS_close, con);
	}

	kmsg("<0>==============================\n");
	kmsg("<0>N94 USERSPACE REACHED - PID 1\n");
	kmsg("<0>Minimal initramfs is alive\n");
	kmsg("<0>==============================\n");
	outfd(1, "\nN94 USERSPACE REACHED\nType help for built-in commands.\n");
	kmsg("<0>N94 CLOCKEVENT TEST: sleeping 1 second\n");
	if (sc2(SYS_nanosleep, (long)&pause, 0) == 0)
		kmsg("<0>N94 CLOCKEVENT TICK OK: nanosleep returned\n");
	else
		kmsg("<0>N94 CLOCKEVENT TEST ERROR: nanosleep failed\n");

	graphical_shell();
	if (con >= 0)
		shell();
	for (;;)
		sc2(SYS_nanosleep, (long)&pause, 0);
}
