#include "Bridge.h"
#include <stdint.h>

// The mkxp archive links SDL2 without shipping its headers. Keep the
// SDL2 window event prefix and the 64-bit SDL_Event union padding here.
typedef union SDL_Event {
    struct {
        uint32_t type, timestamp, windowID;
        uint8_t event, padding[3];
        int32_t data1, data2;
    } window;
    uint64_t storage[7];
} SDL_Event;

extern int SDL_PushEvent(SDL_Event *event);
extern struct SDL_Window *SDL_GetKeyboardFocus(void);
extern uint32_t SDL_GetWindowID(struct SDL_Window *window);

void changedRefreshDrawable(int width, int height) {
    // mkxp handles SIZE_CHANGED by querying SDL_Metal_GetDrawableSize.
    // The event itself carries logical points, not drawable pixels.
    enum { SDL_WINDOWEVENT = 0x200, SDL_WINDOWEVENT_SIZE_CHANGED = 6 };
    struct SDL_Window *window = SDL_GetKeyboardFocus();
    SDL_Event event = {0};
    event.window.type = SDL_WINDOWEVENT;
    event.window.windowID = window ? SDL_GetWindowID(window) : 1;
    event.window.event = SDL_WINDOWEVENT_SIZE_CHANGED;
    event.window.data1 = width;
    event.window.data2 = height;
    SDL_PushEvent(&event);
}
