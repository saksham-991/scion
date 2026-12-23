/* account.m — Accounts / AppleAccount stubs (aliased to Foundation by the loader). Safari soft-links
 * AppleAccount.framework for the primary Apple Account; this machine has none signed in, so every
 * account query answers "no account" while the classes and constants Safari looks up exist. */
#import <Foundation/Foundation.h>

NSString *const ACAccountTypeIdentifierAppleAccount = @"com.apple.account.AppleAccount";
NSString *const ACAccountDataclassBookmarks = @"com.apple.bookmarks";

@interface ACAccountType : NSObject
+ (instancetype)accountTypeWithAccountTypeIdentifier:(NSString *)ident;
- (NSString *)identifier;
@end
@implementation ACAccountType {
    NSString *_identifier;
}
+ (instancetype)accountTypeWithAccountTypeIdentifier:(NSString *)ident {
    ACAccountType *t = [[[self alloc] init] autorelease];
    t->_identifier = [ident copy];
    return t;
}
- (NSString *)identifier { return _identifier; }
- (NSString *)description { return [NSString stringWithFormat:@"<ACAccountType: %@>", _identifier]; }
- (void)dealloc { [_identifier release]; [super dealloc]; }
@end

@interface ACAccount : NSObject
- (NSString *)identifier;
- (NSString *)username;
- (ACAccountType *)accountType;
- (NSString *)aa_altDSID;
- (BOOL)aa_isManagedAppleID;
- (BOOL)aa_needsToVerifyTerms;
- (BOOL)aa_isAccountClass:(Class)c;
@end
@implementation ACAccount {
    NSString *_identifier, *_username;
    ACAccountType *_accountType;
}
- (NSString *)identifier { return _identifier; }
- (NSString *)username { return _username; }
- (ACAccountType *)accountType { return _accountType; }
- (NSString *)aa_altDSID { return nil; }
- (BOOL)aa_isManagedAppleID { return NO; }
- (BOOL)aa_needsToVerifyTerms { return NO; }
- (BOOL)aa_isAccountClass:(Class)c { return c && [self isKindOfClass:c]; }
- (void)dealloc { [_identifier release]; [_username release]; [_accountType release]; [super dealloc]; }
@end

@interface AAAccount : ACAccount @end
@implementation AAAccount @end
/* AppleAccount.framework exports AAAccountClassPrimary as a Class variable (dereferenced by callers) */
Class AAAccountClassPrimary = Nil;
__attribute__((constructor)) static void mw_init_aa_class(void) { AAAccountClassPrimary = [AAAccount class]; }

@interface ACAccountStore : NSObject
- (ACAccountType *)accountTypeWithAccountTypeIdentifier:(NSString *)ident;
- (NSArray *)accountsWithAccountType:(ACAccountType *)type;
- (ACAccount *)accountWithIdentifier:(NSString *)ident;
- (BOOL)saveAccount:(ACAccount *)account withError:(NSError **)error;
- (void)reloadAccounts;
@end
@implementation ACAccountStore
- (ACAccountType *)accountTypeWithAccountTypeIdentifier:(NSString *)ident {
    return [ACAccountType accountTypeWithAccountTypeIdentifier:ident];
}
- (NSArray *)accountsWithAccountType:(ACAccountType *)type { return @[]; }
- (ACAccount *)accountWithIdentifier:(NSString *)ident { return nil; }
- (BOOL)saveAccount:(ACAccount *)account withError:(NSError **)error { return NO; }
- (void)reloadAccounts { }
@end

@interface ACMonitoredAccountStore : NSObject
- (instancetype)initWithAccountTypes:(NSSet *)types delegate:(id)delegate;
- (BOOL)registerSynchronouslyWithError:(NSError **)error;
- (void)stopMonitoring;
- (id)aa_primaryAppleAccount;
- (NSArray *)accountsWithAccountType:(ACAccountType *)type;
@end
@implementation ACMonitoredAccountStore {
    NSSet *_accountTypes;
    id _delegate;
}
- (instancetype)initWithAccountTypes:(NSSet *)types delegate:(id)delegate {
    if ((self = [super init])) { _accountTypes = [types copy]; _delegate = [delegate retain]; }
    return self;
}
- (BOOL)registerSynchronouslyWithError:(NSError **)error { return YES; }
- (void)stopMonitoring { }
- (id)aa_primaryAppleAccount { return nil; }
- (NSArray *)accountsWithAccountType:(ACAccountType *)type { return @[]; }
- (void)dealloc { [_accountTypes release]; [_delegate release]; [super dealloc]; }
@end
