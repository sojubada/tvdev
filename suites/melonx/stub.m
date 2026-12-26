// 시뮬레이터 화면 시험용 가짜 코어. 게임 파일은 줄마다
// 제목/타이틀ID/개발사/버전/종류/버전번호 인 글자 파일이고, 아이콘은 <파일>.jpg 이다.
#define SDL_MAIN_HANDLED
#import <Foundation/Foundation.h>
#import <fcntl.h>
#import "MeloNX-tvOS-Bridging-Header.h"

static NSArray<NSString *> *lines(NSString *path) {
    NSString *s = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
    NSArray *l = [s componentsSeparatedByString:@"\n"];
    return l.count >= 6 ? l : @[@"", @"0000000000000000", @"", @"", @"Application", @"0"];
}
struct GameInfoC get_game_info(int fd, char *ext) {
    struct GameInfoC g; memset(&g, 0, sizeof g);
    char p[PATH_MAX] = {0}; fcntl(fd, F_GETPATH, p);
    NSString *path = @(p); NSArray<NSString *> *l = lines(path);
    strlcpy(g.TitleName, l[0].UTF8String, sizeof g.TitleName);
    strlcpy(g.TitleId, l[1].UTF8String, sizeof g.TitleId);
    strlcpy(g.Developer, l[2].UTF8String, sizeof g.Developer);
    strlcpy(g.Version, l[3].UTF8String, sizeof g.Version);
    NSData *d = [NSData dataWithContentsOfFile:[path stringByAppendingString:@".jpg"]];
    if (d) { g.ImageData = malloc(d.length); memcpy(g.ImageData, d.bytes, d.length); g.ImageSize = (unsigned)d.length; }
    return g;
}
void free_game_info(struct GameInfoC g) { free(g.ImageData); }
char *installed_firmware_version(void) { return strdup("19.0.1"); }
void free_firmware_version(char *p) { free(p); }
char *get_content_meta(const char *path) {
    NSArray<NSString *> *l = lines(@(path));
    NSString *j = [NSString stringWithFormat:@"[{\"TitleId\":\"%@\",\"ApplicationId\":\"%@\",\"Type\":\"%@\",\"Version\":\"%@\",\"VersionNumber\":%d}]",
                   l[1], l[1], l[4], l[3], l[5].intValue];
    return strdup(j.UTF8String);
}
struct DlcNcaListC get_dlc_nca_list(const char *titleId, const char *path) {
    struct DlcNcaListC r = {true, 1, calloc(1, sizeof(struct DlcNcaListItemC))};
    strlcpy(r.items[0].Path, "/stub.nca", 256); r.items[0].TitleId = 1;
    return r;
}
void free_dlc_nca_list(struct DlcNcaListC l) { free(l.items); }
void free_native_string(char *v) { free(v); }
struct UserArrayC get_users(void) { struct UserArrayC u = {0, NULL}; return u; }
void free_users(struct UserArrayC u) { }
void add_user(const char *n) { }
void delete_user(const char *n) { }
void select_user(const char *n) { }
int amiibo_searching_device(void) { return -1; }
int scan_amiibo(const char *a, int r) { return 0; }
void RegisterCallback(const char *n, DataCallbackFn c, void *u) { }
void UnregisterCallback(const char *n) { }
uint8_t InvokeCallback(const char *n, const void *d, int32_t l) { return 0; }
void report_memory_pressure(uint8_t c) { }
void SDL_SetMainReady(void) { }
void SDL_SetiOSEventPump(bool e) { }
bool SDL_Init(SDL_InitFlags f) { return true; }
