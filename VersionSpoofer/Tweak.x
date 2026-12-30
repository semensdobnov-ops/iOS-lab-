#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <CoreFoundation/CoreFoundation.h>
#import <substrate.h>
#import <dlfcn.h>

static NSString * const kIOSLabPreferencesPath =
    @"/var/mobile/Library/Preferences/com.ioslab.versionspoofer.plist";

static BOOL gIOSLabSpoofEnabled = NO;
static NSString *gIOSLabSpoofVersion = @"18.0";

static BOOL IOSLabIsValidVersion(NSString *value) {
    if (![value isKindOfClass:[NSString class]] || value.length == 0) {
        return NO;
    }

    NSArray<NSString *> *parts = [value componentsSeparatedByString:@"."];
    if (parts.count < 2 || parts.count > 3) {
        return NO;
    }

    NSCharacterSet *digits = [NSCharacterSet decimalDigitCharacterSet];
    for (NSString *part in parts) {
        if (part.length == 0 || [part rangeOfCharacterFromSet:digits.invertedSet].location != NSNotFound) {
            return NO;
        }
    }
    return YES;
}

static void IOSLabLoadPreferences(void) {
    NSDictionary *preferences =
        [NSDictionary dictionaryWithContentsOfFile:kIOSLabPreferencesPath];

    BOOL enabled = [preferences[@"Enabled"] respondsToSelector:@selector(boolValue)]
        ? [preferences[@"Enabled"] boolValue]
        : NO;

    NSString *version = preferences[@"ProductVersion"];
    if (IOSLabIsValidVersion(version)) {
        gIOSLabSpoofVersion = [version copy];
    }

    // Disabled by default: installing the package alone must not alter system reporting.
    gIOSLabSpoofEnabled = enabled;
}

static NSOperatingSystemVersion IOSLabSpoofedOperatingSystemVersion(void) {
    NSArray<NSString *> *parts = [gIOSLabSpoofVersion componentsSeparatedByString:@"."];
    NSInteger major = parts.count > 0 ? parts[0].integerValue : 18;
    NSInteger minor = parts.count > 1 ? parts[1].integerValue : 0;
    NSInteger patch = parts.count > 2 ? parts[2].integerValue : 0;

    NSOperatingSystemVersion version = {
        .majorVersion = major,
        .minorVersion = minor,
        .patchVersion = patch
    };
    return version;
}

%hook UIDevice
- (NSString *)systemVersion {
    if (gIOSLabSpoofEnabled) {
        return gIOSLabSpoofVersion;
    }
    return %orig;
}
%end

%hook NSProcessInfo
- (NSOperatingSystemVersion)operatingSystemVersion {
    if (gIOSLabSpoofEnabled) {
        return IOSLabSpoofedOperatingSystemVersion();
    }
    return %orig;
}
%end

typedef CFTypeRef (*IOSLabMGCopyAnswerFunction)(CFStringRef key);
static IOSLabMGCopyAnswerFunction gOriginalMGCopyAnswer = NULL;

static CFTypeRef IOSLabHookedMGCopyAnswer(CFStringRef key) {
    if (gIOSLabSpoofEnabled && key != NULL && CFEqual(key, CFSTR("ProductVersion"))) {
        return CFStringCreateCopy(
            kCFAllocatorDefault,
            (__bridge CFStringRef)gIOSLabSpoofVersion
        );
    }

    if (gOriginalMGCopyAnswer != NULL) {
        return gOriginalMGCopyAnswer(key);
    }
    return NULL;
}

%ctor {
    @autoreleasepool {
        IOSLabLoadPreferences();

        // MobileGestalt is private. Resolve it at runtime rather than linking against it.
        void *handle = dlopen("/usr/lib/libMobileGestalt.dylib", RTLD_LAZY);
        if (handle != NULL) {
            void *symbol = dlsym(handle, "MGCopyAnswer");
            if (symbol != NULL) {
                MSHookFunction(
                    symbol,
                    (void *)IOSLabHookedMGCopyAnswer,
                    (void **)&gOriginalMGCopyAnswer
                );
            }
        }
    }
}
