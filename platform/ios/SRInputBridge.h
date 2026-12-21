#ifndef SR_INPUT_BRIDGE_H
#define SR_INPUT_BRIDGE_H

#import <Foundation/Foundation.h>
#include "SDL.h"
#include <stdint.h>

static inline void SRPostUserEvent(Sint32 code, intptr_t data1, intptr_t data2) {
    SDL_Event event;
    SDL_zero(event);
    event.type = SDL_USEREVENT;
    event.user.code = code;
    event.user.data1 = (void *)data1;
    event.user.data2 = (void *)data2;
    SDL_PushEvent(&event);
}

static inline void SRPostCancelTouch(void) {
    SRPostUserEvent(0x53524354, 0, 0); // SRCT
}

static inline void SRPostInputMode(int flags) {
    SRPostUserEvent(0x5352494d, flags & 3, 0); // SRIM: bit 0 = right-click, bit 1 = hover
}

static inline void SRPostScroll(int direction) {
    SRPostUserEvent(0x53525343, direction, 0); // SRSC
}

static inline void SRPostToggleKeyboard(void) {
    SRPostUserEvent(0x53524b42, 0, 0); // SRKB
}

static inline void SRPostArcadeInput(int controls, int axes, int buttons) {
    SRPostUserEvent(0x53524143, (intptr_t)axes,
                    (intptr_t)((controls & 0x7fffff00) | (buttons & 3))); // SRAC
}

static inline void SRPostKey(SDL_Scancode scancode, SDL_Keycode keycode, BOOL down) {
    SDL_Event event;
    SDL_zero(event);
    event.type = down ? SDL_KEYDOWN : SDL_KEYUP;
    event.key.state = down ? SDL_PRESSED : SDL_RELEASED;
    event.key.repeat = 0;
    event.key.keysym.scancode = scancode;
    event.key.keysym.sym = keycode;
    event.key.keysym.mod = KMOD_NONE;
    SDL_PushEvent(&event);
}

static inline BOOL SRIsRussianPreferred(void) {
    NSString *saved = [[NSUserDefaults standardUserDefaults] stringForKey:@"SRHDLanguage"];
    if ([saved isEqualToString:@"english"]) {
        return NO;
    }
    if ([saved isEqualToString:@"russian"]) {
        return YES;
    }
    NSString *lang = NSLocale.preferredLanguages.firstObject ?: @"en";
    return [lang hasPrefix:@"ru"];
}

#endif /* SR_INPUT_BRIDGE_H */
