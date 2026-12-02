#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <mach-o/dyld.h>
#import <dlfcn.h>

static uintptr_t gBase = 0, gEnd = 0;

static inline BOOL inKM(void *ra) {
    uintptr_t p = (uintptr_t)ra;
    return gBase && p >= gBase && p < gEnd;
}

@implementation NSUserDefaults (KMFix)
- (NSInteger)km_integerForKey:(NSString *)k {
    if (inKM(__builtin_return_address(0))) {
        NSLog(@"[km] int  %@ -> 2147483647", k);
        return 2147483647;
    }
    return [self km_integerForKey:k];
}
- (NSString *)km_stringForKey:(NSString *)k {
    if (inKM(__builtin_return_address(0))) {
        NSLog(@"[km] str  %@ -> fake", k);
        return @"KINGMOD-VALID-0000-0000";
    }
    return [self km_stringForKey:k];
}
- (BOOL)km_boolForKey:(NSString *)k {
    if (inKM(__builtin_return_address(0))) {
        NSLog(@"[km] bool %@ -> YES", k);
        return YES;
    }
    return [self km_boolForKey:k];
}
- (id)km_objectForKey:(NSString *)k {
    if (inKM(__builtin_return_address(0))) {
        NSLog(@"[km] obj  %@", k);
    }
    return [self km_objectForKey:k];
}
@end

@implementation NSString (KMFix)
- (BOOL)km_isEqualToString:(NSString *)s {
    if (inKM(__builtin_return_address(0))) {
        NSLog(@"[km] eq   %@ == %@ -> YES", self, s);
        return YES;
    }
    return [self km_isEqualToString:s];
}
@end

static void swz(Class c, SEL a, SEL b) {
    Method ma = class_getInstanceMethod(c, a);
    Method mb = class_getInstanceMethod(c, b);
    if (ma && mb) method_exchangeImplementations(ma, mb);
}

__attribute__((constructor))
static void kmfix_init(void) {
    for (uint32_t i = 0; i < _dyld_image_count(); i++) {
        const char *n = _dyld_get_image_name(i);
        if (n && strstr(n, "Kingmod")) {
            gBase = (uintptr_t)_dyld_get_image_header(i);
            gEnd  = gBase + 0x6700000;
            NSLog(@"[km] Kingmod %p..%p", (void*)gBase, (void*)gEnd);
        }
    }
    if (!gBase) { NSLog(@"[km] Kingmod not found"); return; }

    swz([NSUserDefaults class], @selector(integerForKey:), @selector(km_integerForKey:));
    swz([NSUserDefaults class], @selector(stringForKey:),  @selector(km_stringForKey:));
    swz([NSUserDefaults class], @selector(boolForKey:),    @selector(km_boolForKey:));
    swz([NSUserDefaults class], @selector(objectForKey:),  @selector(km_objectForKey:));
    swz([NSString class], @selector(isEqualToString:),     @selector(km_isEqualToString:));
    NSLog(@"[km] armed");
}