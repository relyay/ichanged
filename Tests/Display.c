// Run with the host SDL2 headers to check the event ABI used by Bridge.c.
// cc -ISources/Bridge/include Sources/Bridge/Bridge.c Tests/Display.c -lSDL2 -o .build/display-tests
#include <SDL2/SDL.h>
#include <assert.h>
#include <stdio.h>
#include "Bridge.h"

int main(void) {
    assert(SDL_Init(SDL_INIT_EVENTS) == 0);
    changedRefreshDrawable(896, 414);
    SDL_Event event;
    assert(SDL_PollEvent(&event) == 1);
    assert(event.type == SDL_WINDOWEVENT);
    assert(event.window.event == SDL_WINDOWEVENT_SIZE_CHANGED);
    assert(event.window.data1 == 896 && event.window.data2 == 414);
    SDL_Quit();
    puts("SDL2 received the landscape size in logical points");
    return 0;
}
