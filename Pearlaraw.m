#import <Foundation/Foundation.h>
#import <objc/runtime.h>

// Fake free space reported to the app: 1 TiB. Lower it if you want.
static const long long kFake = 0x10000000000LL;

static NSArray *capKeys(void) {
    return @[ @"NSURLVolumeAvailableCapacityForImportantUsageKey",
              @"NSURLVolumeAvailableCapacityForOpportunisticUsageKey",
              @"NSURLVolumeAvailableCapacityKey",
              @"NSURLVolumeTotalCapacityKey" ];
}

static void swizzle(Class cls, SEL a, SEL b) {
    if (!cls) return;
    Method m1 = class_getInstanceMethod(cls, a);
    Method m2 = class_getInstanceMethod(cls, b);
    if (m1 && m2) method_exchangeImplementations(m1, m2);
}

#pragma mark - FileManager

@interface NSFileManager (PR)
@end
@implementation NSFileManager (PR)
- (NSDictionary *)pr_attrs:(NSString *)p error:(NSError **)e {
    NSDictionary *d = [self pr_attrs:p error:e];
    if (!d) return d;
    NSMutableDictionary *m = [d mutableCopy];
    m[@"NSFileSystemFreeSize"] = @(kFake);
    m[@"NSFileSystemSize"]     = @(kFake);
    return m;
}
@end

#pragma mark - NSURL

@interface NSURL (PR)
@end
@implementation NSURL (PR)
- (BOOL)pr_getRes:(id *)v forKey:(NSString *)k error:(NSError **)e {
    if ([capKeys() containsObject:k]) {
        if (v) *v = @(kFake);
        return YES;
    }
    return [self pr_getRes:v forKey:k error:e];
}
- (NSDictionary *)pr_resValues:(NSArray *)keys error:(NSError **)e {
    NSDictionary *d = [self pr_resValues:keys error:e];
    NSMutableDictionary *m = d ? [d mutableCopy] : [NSMutableDictionary dictionary];
    for (NSString *k in capKeys()) m[k] = @(kFake);
    return m;
}
@end

#pragma mark - NSURLResourceValues

@interface NSURLResourceValues (PR)
@end
@implementation NSURLResourceValues (PR)
- (NSNumber *)pr_free      { return @(kFake); }
- (NSNumber *)pr_freeImp   { return @(kFake); }
- (NSNumber *)pr_freeOpp   { return @(kFake); }
- (NSNumber *)pr_total     { return @(kFake); }
@end

#pragma mark - Init

__attribute__((constructor))
static void pr_init(void) {
    NSLog(@"[PearlaRaw] loaded, reporting %lld free bytes", kFake);

    swizzle(objc_getClass("NSFileManager"),
            @selector(attributesOfFileSystemForPath:error:),
            @selector(pr_attrs:error:));

    swizzle(objc_getClass("NSURL"),
            @selector(getResourceValue:forKey:error:),
            @selector(pr_getRes:forKey:error:));
    swizzle(objc_getClass("NSURL"),
            @selector(resourceValuesForKeys:error:),
            @selector(pr_resValues:error:));

    Class rv = objc_getClass("NSURLResourceValues");
    swizzle(rv, @selector(volumeAvailableCapacity), @selector(pr_free));
    swizzle(rv, @selector(volumeAvailableCapacityForImportantUsage), @selector(pr_freeImp));
    swizzle(rv, @selector(volumeAvailableCapacityForOpportunisticUsage), @selector(pr_freeOpp));
    swizzle(rv, @selector(volumeTotalCapacity), @selector(pr_total));
}
