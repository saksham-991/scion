/* opengl.m - OpenGL.framework shim.
 *
 * WebKit's PAL::OpenGLLibrary dlopens /System/Library/Frameworks/OpenGL.framework/OpenGL
 * and traps when the handle is NULL. Scion has no GPU-backed OpenGL for guests, so this
 * exports the CGL entry points WebKit soft-links with one benign fake renderer and a
 * fake pixel format, enough for the capability queries to answer and proceed. */

#include <stdint.h>
#include <stdlib.h>

typedef struct _CGLPixelFormatObject *CGLPixelFormatObj;
typedef struct _CGLRendererInfoObject *CGLRendererInfoObj;
typedef int CGLError;
typedef int GLint;
typedef uint32_t GLuint;
typedef int CGLPixelFormatAttribute;

enum { kCGLNoError = 0 };

/* One fake pixel format: WebKit only stores and releases it. */
CGLError CGLChoosePixelFormat(const CGLPixelFormatAttribute *attribs, CGLPixelFormatObj *pix, GLint *npix) {
    if (pix) *pix = (CGLPixelFormatObj)calloc(1, 32);
    if (npix) *npix = 1;
    return kCGLNoError;
}
void CGLReleasePixelFormat(CGLPixelFormatObj pix) { free(pix); }

/* One fake renderer: describe everything as 0 (unknown). */
CGLError CGLQueryRendererInfo(GLuint display_mask, CGLRendererInfoObj *rend, GLint *nrend) {
    if (rend) *rend = (CGLRendererInfoObj)calloc(1, 32);
    if (nrend) *nrend = 1;
    return kCGLNoError;
}
CGLError CGLDescribeRenderer(CGLRendererInfoObj rend, GLint rend_num, int prop, GLint *value) {
    if (value) *value = 0;
    return kCGLNoError;
}
CGLError CGLDestroyRendererInfo(CGLRendererInfoObj rend) { free(rend); return kCGLNoError; }
