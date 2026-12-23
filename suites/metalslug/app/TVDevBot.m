// 시험용 조종기. CI 가 받아 온 앱 사본에만 들어간다(앱 저장소에는 넣지 않는다).
//   -bot play            적을 보고 스스로 싸우며 오른쪽으로 간다
//   -bot walk            쏘지 않고 오른쪽으로만 간다(-god YES 와 함께)
//   -bot pause           키보드 이벤트로 일시정지·탑승을 길게 누른다
//   -god YES             체력을 계속 채운다
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "TVOSGameBridge.h"

@interface TVDevKey : UIKey @end
@implementation TVDevKey { @public UIKeyboardHIDUsage _u; NSString *_c; }
- (UIKeyboardHIDUsage)keyCode { return _u; }
- (NSString *)characters { return _c; }
- (NSString *)charactersIgnoringModifiers { return _c; }
@end
@interface TVDevPress : UIPress @end
@implementation TVDevPress { @public TVDevKey *_k; UIPressType _t; }
- (UIKey *)key { return _k; }
- (UIPressType)type { return _t; }
- (UIPressPhase)phase { return UIPressPhaseBegan; }
@end

static NSString *gMode; static BOOL gGod; static FILE *gOut; static IMP gPoll;
static int gFrames; static CFTimeInterval gT0, gLast; static double gWorst;

static void key(TVOSGameView *v, UIKeyboardHIDUsage u, NSString *c, BOOL down) {
    TVDevPress *p = [TVDevPress new]; TVDevKey *k = [TVDevKey new];
    k->_u = u; k->_c = c; p->_k = k; p->_t = (UIPressType)(2000 + u);
    NSSet *s = [NSSet setWithObject:p];
    if (down) [v pressesBegan:s withEvent:nil]; else [v pressesEnded:s withEvent:nil];
}

static uint32_t think(ms_game_state_t *g) {
    ms_player_t *p = &g->player; uint32_t m = MS_INPUT_RIGHT; int t = gFrames;
    if ([gMode isEqualToString:@"walk"]) return m;
    float px = p->x + p->w / 2, best = 1e9; ms_enemy_t *near_ = NULL;
    for (int i = 0; i < MS_MAX_ENEMIES; i++) {
        ms_enemy_t *e = &g->enemies[i];
        if (!e->active || e->death_timer > 0 || e->x > g->camera_x + g->view_width) continue;
        float d = fabsf(e->x + 24 - px);
        if (d < best) { best = d; near_ = e; }
    }
    if (near_ && best < 620) {
        float dx = near_->x + 24 - px; BOOL high = near_->y < p->y - 60;
        if (high) {
            if (fabsf(dx) < 26) { m = MS_INPUT_UP | MS_INPUT_FIRE; }
            else m = dx > 0 ? MS_INPUT_RIGHT : MS_INPUT_LEFT;
        } else {
            m = best < 320 ? 0 : MS_INPUT_RIGHT;
            if (dx < 0) m = p->facing > 0 ? MS_INPUT_LEFT : 0;
            m |= MS_INPUT_FIRE;
            if (best < 420 && t % 90 == 0) m |= MS_INPUT_GRENADE;
        }
    }
    for (int i = 0; i < MS_MAX_BULLETS; i++) {
        ms_bullet_t *b = &g->bullets[i];
        if (b->active && !b->from_player && fabsf(b->x - px) < 130 && b->y > p->y - 90) m |= MS_INPUT_JUMP;
    }
    return m;
}

static uint32_t poll(TVOSGameView *v, SEL _cmd) {
    ms_game_state_t *g = v.gameState; gFrames++;
    CFTimeInterval now = CACurrentMediaTime();
    if (!gT0) gT0 = now; else if (now - gLast > gWorst) gWorst = now - gLast;
    gLast = now;
    if (gGod && !g->game_over) g->player.hp = 5;
    uint32_t m = ((uint32_t (*)(id, SEL))gPoll)(v, _cmd);
    if ([gMode isEqualToString:@"pause"]) {
        if (gFrames == 60)  key(v, UIKeyboardHIDUsageKeyboardP, @"p", YES);
        if (gFrames == 75)  key(v, UIKeyboardHIDUsageKeyboardP, @"p", NO);
        if (gFrames == 200) key(v, UIKeyboardHIDUsageKeyboardP, @"p", YES);
        if (gFrames == 216) key(v, UIKeyboardHIDUsageKeyboardP, @"p", NO);
        if (gFrames == 340) key(v, UIKeyboardHIDUsageKeyboardE, @"e", YES);
        if (gFrames == 350) key(v, UIKeyboardHIDUsageKeyboardE, @"e", NO);
        if (gFrames < 380) fprintf(gOut, "P f=%d paused=%d slug=%d sfx=%u\n", gFrames, g->paused, g->player.in_slug, g->sfx_events);
    } else {
        if ([gMode isEqualToString:@"slug"]) {
            if (gFrames == 160) key(v, UIKeyboardHIDUsageKeyboardE, @"ㄷ", YES);
            if (gFrames == 175) key(v, UIKeyboardHIDUsageKeyboardE, @"ㄷ", NO);
        }
        if (g->game_over) { if (gFrames % 200 == 0) m |= MS_INPUT_FIRE; }
        else if (g->tick_count > 60) m |= think(g);
    }
    if (gFrames % 30 == 0) {
        float vis = v.bounds.size.width / (v.bounds.size.height * 0.78 / MS_GROUND_Y);
        int off = 0, alive = 0;
        for (int i = 0; i < MS_MAX_BULLETS; i++) if (g->bullets[i].active && !g->bullets[i].from_player) off += g->bullets[i].x - g->camera_x > vis;
        for (int i = 0; i < MS_MAX_ENEMIES; i++) alive += g->enemies[i].active;
        fprintf(gOut, "S t=%.2f f=%d tick=%u x=%.0f cam=%.0f view=%.0f onscreen=%d hp=%d slug=%d gren=%d score=%d over=%d paused=%d sfx=%u alive=%d stage=%d clear=%d boss=%d weapon=%d ammo=%d rescued=%d offbullets=%d worst=%.0fms scale=%.2f\n",
            now - gT0, gFrames, g->tick_count, g->player.x, g->camera_x, vis, g->player.x - g->camera_x < vis, g->player.hp, g->player.in_slug,
            g->player.grenade_count, g->score, g->game_over, g->paused, g->sfx_events, alive, g->stage_index, g->stage_clear, g->boss_fight, g->player.weapon, g->player.ammo, g->rescued_count, off, gWorst * 1000, v.contentScaleFactor);
        gWorst = 0; fflush(gOut);
    }
    return m;
}

@interface TVDevBot : NSObject @end
@implementation TVDevBot
+ (void)load {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    gMode = [d stringForKey:@"bot"]; if (!gMode) return;
    gGod = [d boolForKey:@"god"];
    NSString *dir = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
    gOut = fopen([dir stringByAppendingPathComponent:@"bot.log"].UTF8String, "w");
    Method me = class_getInstanceMethod(TVOSGameView.class, @selector(pollCombinedInputMask));
    gPoll = method_setImplementation(me, (IMP)poll);
}
@end
