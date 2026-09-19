typedef unsigned char u8;
typedef unsigned int u32;

static const u8 font[37][7] = {
    {14,17,17,31,17,17,17}, {30,17,17,30,17,17,30},
    {15,16,16,16,16,16,15}, {30,17,17,17,17,17,30},
    {31,16,16,30,16,16,31}, {31,16,16,30,16,16,16},
    {15,16,16,23,17,17,14}, {17,17,17,31,17,17,17},
    {31,4,4,4,4,4,31},      {7,2,2,2,18,18,12},
    {17,18,20,24,20,18,17}, {16,16,16,16,16,16,31},
    {17,27,21,21,17,17,17}, {17,25,21,19,17,17,17},
    {14,17,17,17,17,17,14}, {30,17,17,30,16,16,16},
    {14,17,17,17,21,18,13}, {30,17,17,30,20,18,17},
    {15,16,16,14,1,1,30},   {31,4,4,4,4,4,4},
    {17,17,17,17,17,17,14}, {17,17,17,17,17,10,4},
    {17,17,17,21,21,21,10}, {17,17,10,4,10,17,17},
    {17,17,10,4,4,4,4},     {31,1,2,4,8,16,31},
    {14,17,19,21,25,17,14}, {4,12,4,4,4,4,14},
    {14,17,1,2,4,8,31},     {30,1,1,14,1,1,30},
    {2,6,10,18,31,2,2},     {31,16,16,30,1,1,30},
    {14,16,16,30,17,17,14}, {31,1,2,4,8,8,8},
    {14,17,17,14,17,17,14}, {14,17,17,15,1,1,14},
    {0,4,4,0,4,4,0}
};

struct console {
    volatile u32 *fb;
    u32 x;
    u32 y;
    u32 color;
};

static const u8 *glyph(char c)
{
    if (c >= 'A' && c <= 'Z') return font[c - 'A'];
    if (c >= '0' && c <= '9') return font[26 + c - '0'];
    if (c == ':') return font[36];
    return 0;
}

static void putc(struct console *c, char ch)
{
    const u8 *g;
    u32 row, col, sy, sx;

    if (ch == '\n') {
        c->x = 10;
        c->y += 40;
        return;
    }
    if (ch == ' ') {
        c->x += 24;
        return;
    }

    g = glyph(ch);
    if (!g) return;
    for (row = 0; row < 7; row++) {
        for (col = 0; col < 5; col++) {
            if (!(g[row] & (1u << (4 - col)))) continue;
            for (sy = 0; sy < 4; sy++) {
                for (sx = 0; sx < 4; sx++) {
                    u32 x = c->x + col * 4 + sx;
                    u32 y = c->y + row * 4 + sy;
                    if (x < 640 && y < 960)
                        c->fb[y * 640 + x] = c->color;
                }
            }
        }
    }
    c->x += 24;
}

static void puts(struct console *c, const char *s)
{
    while (*s) putc(c, *s++);
}

static void puthex(struct console *c, u32 value)
{
    static const char digits[] = "0123456789ABCDEF";
    int shift;
    for (shift = 28; shift >= 0; shift -= 4)
        putc(c, digits[(value >> shift) & 15]);
}

__attribute__((section(".text.start"), used))
int _start(void)
{
    struct console c;
    volatile u32 *line;

    c.fb = (volatile u32 *)0x9f7aa000u;
    c.x = 10;
    c.y = 10;
    c.color = 0x00ffffffu;

    puts(&c, "N94 PAYLOAD CONSOLE\n");
    puts(&c, "FRAMEBUFFER ONLINE\n");
    puts(&c, "ADDRESS: 9F7AA000\n");
    puts(&c, "STATUS: OK");

    /* A5 maps this RAM cacheable; make the LCD DMA observe our stores. */
    for (line = c.fb; line < c.fb + (640u * 960u); line += 8)
        __asm__ volatile("mcr p15, 0, %0, c7, c10, 1" :: "r"(line) : "memory");
    __asm__ volatile("dsb sy" ::: "memory");
    return 0;
}
