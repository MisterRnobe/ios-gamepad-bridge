#define SDL_MAIN_HANDLED
#ifdef TEST3
#include <SDL3/SDL.h>
#include <SDL3/SDL_main.h>
#else
#include <SDL2/SDL.h>
#endif
#include <stdio.h>
#include <string.h>
int main(void) {
    SDL_SetMainReady();
    const char *guid="05006042ac050000010000004f066d01";
#ifdef TEST3
    if(!SDL_Init(SDL_INIT_GAMEPAD)) { puts(SDL_GetError()); return 2; }
    char *m=SDL_GetGamepadMappingForGUID(SDL_StringToGUID(guid));
#else
    if(SDL_Init(SDL_INIT_GAMECONTROLLER)) { puts(SDL_GetError()); return 2; }
    char *m=SDL_GameControllerMappingForGUID(SDL_JoystickGetGUIDFromString(guid));
#endif
    puts(m?m:"missing");
    int failed=!m || !strstr(m,"start:b6,") || strstr(m,"guide:b6,");
    SDL_free(m);
    SDL_Quit();
    return failed;
}
