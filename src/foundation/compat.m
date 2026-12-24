/* compat.m - data constants that WebKit & friends import but nothing in the shim tree
 * exports. Missing data imports bind to the loud exit stub, and the usual
 * "address of variable, then load its value" sequence turns the stub code bytes into
 * a bogus object pointer, crashing objc_msgSend far from the cause. Values are the
 * symbol names themselves (only the process ever compares them) unless a real value
 * is meaningful. Generated from a static scan of WebKit double-deref binds; see
 * safaribringup.md. */

const void *APSEnvironmentProduction = @"APSEnvironmentProduction";
const void *NSExtensionPointName = @"NSExtensionPointName";
const void *NSExtensionPointIdentifier = @"NSExtensionPointIdentifier";
const void *NSExtensionIdentifierName = @"NSExtensionIdentifierName";
/* weak data import from AuthenticationServicesCore (not shipped): a real zero cell, so Safari's
 * unguarded `ldr x4, [x8]` reads nil instead of faulting on a NULL address */
const void *CPProfilePreferencesChangedNotification = 0;
const void *NSAccessibilityBoundsForRangeParameterizedAttribute = @"NSAccessibilityBoundsForRangeParameterizedAttribute";
const void *NSAccessibilityChildrenAttribute = @"NSAccessibilityChildrenAttribute";
const void *NSAccessibilityDescriptionAttribute = @"NSAccessibilityDescriptionAttribute";
const void *NSAccessibilityEnabledAttribute = @"NSAccessibilityEnabledAttribute";
const void *NSAccessibilityFocusedAttribute = @"NSAccessibilityFocusedAttribute";
const void *NSAccessibilityGroupRole = @"NSAccessibilityGroupRole";
const void *NSAccessibilityLineForIndexParameterizedAttribute = @"NSAccessibilityLineForIndexParameterizedAttribute";
const void *NSAccessibilityParentAttribute = @"NSAccessibilityParentAttribute";
const void *NSAccessibilityPopoverRole = @"NSAccessibilityPopoverRole";
const void *NSAccessibilityPositionAttribute = @"NSAccessibilityPositionAttribute";
const void *NSAccessibilityRangeForLineParameterizedAttribute = @"NSAccessibilityRangeForLineParameterizedAttribute";
const void *NSAccessibilityRoleAttribute = @"NSAccessibilityRoleAttribute";
const void *NSAccessibilityRoleDescriptionAttribute = @"NSAccessibilityRoleDescriptionAttribute";
const void *NSAccessibilityShowMenuAction = @"NSAccessibilityShowMenuAction";
const void *NSAccessibilitySizeAttribute = @"NSAccessibilitySizeAttribute";
const void *NSAccessibilityStringForRangeParameterizedAttribute = @"NSAccessibilityStringForRangeParameterizedAttribute";
const void *NSAccessibilitySubroleAttribute = @"NSAccessibilitySubroleAttribute";
const void *NSAccessibilityTopLevelUIElementAttribute = @"NSAccessibilityTopLevelUIElementAttribute";
const void *NSAccessibilityVisibleChildrenAttribute = @"NSAccessibilityVisibleChildrenAttribute";
const void *NSAccessibilityWindowAttribute = @"NSAccessibilityWindowAttribute";
const void *NSAllRomanInputSourcesLocaleIdentifier = @"NSAllRomanInputSourcesLocaleIdentifier";
const void *NSAppearanceNameAccessibilityHighContrastDarkAqua = @"NSAppearanceNameAccessibilityHighContrastDarkAqua";
const void *NSAppearanceNameAccessibilityHighContrastVibrantDark = @"NSAppearanceNameAccessibilityHighContrastVibrantDark";
const void *NSBaseURLDocumentOption = @"NSBaseURLDocumentOption";
const void *NSCharacterEncodingDocumentOption = @"NSCharacterEncodingDocumentOption";
const void *NSColorPboardType = @"NSColorPboardType";
const void *NSFilenamesPboardType = @"NSFilenamesPboardType";
const void *NSFilesPromisePboardType = @"NSFilesPromisePboardType";
const void *NSGrammarCorrections = @"NSGrammarCorrections";
const void *NSGrammarRange = @"NSGrammarRange";
const void *NSGrammarUserDescription = @"NSGrammarUserDescription";
const void *NSHTMLPboardType = @"NSHTMLPboardType";
const void *NSImageNameTouchBarExitFullScreenTemplate = @"NSImageNameTouchBarExitFullScreenTemplate";
const void *NSMarkedClauseSegmentAttributeName = @"NSMarkedClauseSegmentAttributeName";
const void *NSObjectNotAvailableException = @"NSObjectNotAvailableException";
const void *NSPDFPboardType = @"NSPDFPboardType";
const void *NSPasteboardTypeHTML = @"NSPasteboardTypeHTML";
const void *NSPasteboardTypeRTF = @"NSPasteboardTypeRTF";
const void *NSPasteboardTypeRTFD = @"NSPasteboardTypeRTFD";
const void *NSPasteboardTypeTIFF = @"NSPasteboardTypeTIFF";
const void *NSPreferredScrollerStyleDidChangeNotification = @"NSPreferredScrollerStyleDidChangeNotification";
const void *NSPrintFirstPage = @"NSPrintFirstPage";
const void *NSPrintLastPage = @"NSPrintLastPage";
const void *NSPrintScalingFactor = @"NSPrintScalingFactor";
const void *NSProgressFileOperationKindDownloading = @"NSProgressFileOperationKindDownloading";
const void *NSProgressKindFile = @"NSProgressKindFile";
const void *NSRTFDPboardType = @"NSRTFDPboardType";
const void *NSRTFPboardType = @"NSRTFPboardType";
const void *NSScreenColorSpaceDidChangeNotification = @"NSScreenColorSpaceDidChangeNotification";
const void *NSTIFFPboardType = @"NSTIFFPboardType";
const void *NSTextAlternativesAttributeName = @"NSTextAlternativesAttributeName";
const void *NSTextCheckingInsertionPointKey = @"NSTextCheckingInsertionPointKey";
const void *NSTextCheckingSuppressInitialCapitalizationKey = @"NSTextCheckingSuppressInitialCapitalizationKey";
const void *NSTextCompletionAttributeName = @"NSTextCompletionAttributeName";
const void *NSTextEncodingNameDocumentOption = @"NSTextEncodingNameDocumentOption";
const void *NSTextInsertionUndoableAttributeName = @"NSTextInsertionUndoableAttributeName";
const void *NSTextSizeMultiplierDocumentOption = @"NSTextSizeMultiplierDocumentOption";
const void *NSTimeoutDocumentOption = @"NSTimeoutDocumentOption";
const void *NSTouchBarDidExitCustomization = @"NSTouchBarDidExitCustomization";
const void *NSTouchBarItemIdentifierCandidateList = @"NSTouchBarItemIdentifierCandidateList";
const void *NSTouchBarItemIdentifierCharacterPicker = @"NSTouchBarItemIdentifierCharacterPicker";
const void *NSTouchBarItemIdentifierFlexibleSpace = @"NSTouchBarItemIdentifierFlexibleSpace";
const void *NSTouchBarItemIdentifierTextAlignment = @"NSTouchBarItemIdentifierTextAlignment";
const void *NSTouchBarItemIdentifierTextColorPicker = @"NSTouchBarItemIdentifierTextColorPicker";
const void *NSTouchBarItemIdentifierTextFormat = @"NSTouchBarItemIdentifierTextFormat";
const void *NSTouchBarItemIdentifierTextList = @"NSTouchBarItemIdentifierTextList";
const void *NSTouchBarItemIdentifierTextStyle = @"NSTouchBarItemIdentifierTextStyle";
const void *NSTouchBarWillEnterCustomization = @"NSTouchBarWillEnterCustomization";
const void *NSURLPboardType = @"NSURLPboardType";
const void *NSWebPreferencesDocumentOption = @"NSWebPreferencesDocumentOption";
const void *NSWebResourceLoadDelegateDocumentOption = @"NSWebResourceLoadDelegateDocumentOption";
const void *NSWindowDidOrderOffScreenNotification = @"NSWindowDidOrderOffScreenNotification";
const void *NSWindowDidOrderOnScreenNotification = @"NSWindowDidOrderOnScreenNotification";
const void *NSWindowWillBeginSheetNotification = @"NSWindowWillBeginSheetNotification";
const void *NSWorkspaceActiveSpaceDidChangeNotification = @"NSWorkspaceActiveSpaceDidChangeNotification";
const void *UTTypeFolder = @"UTTypeFolder";
const void *UTTypePDF = @"UTTypePDF";
const void *_NSWindowDidChangeContentsHostedInLayerSurfaceNotification = @"_NSWindowDidChangeContentsHostedInLayerSurfaceNotification";
const void *_kCFSystemVersionBuildVersionKey = @"_kCFSystemVersionBuildVersionKey";
const void *_kCFSystemVersionProductUserVisibleVersionKey = @"_kCFSystemVersionProductUserVisibleVersionKey";
const void *_kCFSystemVersionProductVersionKey = @"ProductVersion";
const void *_kCFURLCachePartitionKey = @"_kCFURLCachePartitionKey";
const void *_kCFURLStorageSessionIsPrivate = @"_kCFURLStorageSessionIsPrivate";
const void *_kCFURLConnectionPropertyShouldSniff = @"_kCFURLConnectionPropertyShouldSniff";
const void *_kLSAuditTokenKey = @"_kLSAuditTokenKey";
const void *_kLSDisplayNameKey = @"_kLSDisplayNameKey";
const void *_kLSOpenOptionActivateKey = @"_kLSOpenOptionActivateKey";
const void *_kLSOpenOptionAddToRecentsKey = @"_kLSOpenOptionAddToRecentsKey";
const void *_kLSOpenOptionBackgroundLaunchKey = @"_kLSOpenOptionBackgroundLaunchKey";
const void *_kLSOpenOptionHideKey = @"_kLSOpenOptionHideKey";
const void *_kLSOpenOptionPreferRunningInstanceKey = @"_kLSOpenOptionPreferRunningInstanceKey";
const void *_kLSPersistenceSuppressRelaunchAtLoginKey = @"_kLSPersistenceSuppressRelaunchAtLoginKey";
const void *_nw_content_context_default_message = @"_nw_content_context_default_message";
const void *_nw_parameters_configure_protocol_default_configuration = @"_nw_parameters_configure_protocol_default_configuration";
const void *_nw_parameters_configure_protocol_disable = @"_nw_parameters_configure_protocol_disable";
const void *kAXInterfaceDifferentiateWithoutColorKey = @"kAXInterfaceDifferentiateWithoutColorKey";
const void *kAXInterfaceIncreaseContrastKey = @"kAXInterfaceIncreaseContrastKey";
const void *kAXInterfaceReduceMotionKey = @"kAXInterfaceReduceMotionKey";
const void *kAXSAccessibilityPreferenceDomain = @"kAXSAccessibilityPreferenceDomain";
const void *kAXSEnhanceTextLegibilityChangedNotification = @"kAXSEnhanceTextLegibilityChangedNotification";
const void *SSBSafeBrowsingEnabledStateDidChangeNotification = @"SSBSafeBrowsingEnabledStateDidChangeNotification";
const void *kCAContextCIFilterBehavior = @"kCAContextCIFilterBehavior";
const void *kCAContextPortNumber = @"kCAContextPortNumber";
const void *kCACornerCurveCircular = @"kCACornerCurveCircular";
const void *kCAFillModeBoth = @"kCAFillModeBoth";
const void *kCAFillModeForwards = @"kCAFillModeForwards";
const void *kCAFillRuleEvenOdd = @"kCAFillRuleEvenOdd";
const void *kCAFillRuleNonZero = @"kCAFillRuleNonZero";
const void *kCAFilterColorInvert = @"kCAFilterColorInvert";
const void *kCAFilterLinear = @"kCAFilterLinear";
const void *kCAFilterNearest = @"kCAFilterNearest";
const void *kCAFilterTrilinear = @"kCAFilterTrilinear";
const void *kCAGravityTopLeft = @"kCAGravityTopLeft";
const void *kCAMediaTimingFunctionEaseInEaseOut = @"kCAMediaTimingFunctionEaseInEaseOut";
const void *kCAMediaTimingFunctionLinear = @"kCAMediaTimingFunctionLinear";
const void *kCFHTTPCookieLocalFileDomain = @"kCFHTTPCookieLocalFileDomain";
const void *kCFHTTPVersion1_1 = @"kCFHTTPVersion1_1";
const void *kCFStreamPropertyDataWritten = @"kCFStreamPropertyDataWritten";
const void *kCFStreamPropertyHTTPProxyHost = @"kCFStreamPropertyHTTPProxyHost";
const void *kCFStreamPropertyHTTPProxyPort = @"kCFStreamPropertyHTTPProxyPort";
const void *kCFStreamPropertyHTTPSProxyHost = @"kCFStreamPropertyHTTPSProxyHost";
const void *kCFStreamPropertyHTTPSProxyPort = @"kCFStreamPropertyHTTPSProxyPort";
const void *kCFURLRequestContentDecoderSkipURLCheck = @"kCFURLRequestContentDecoderSkipURLCheck";
const void *kCGDataProviderHasHighLatency = @"kCGDataProviderHasHighLatency";
const void *kCGDataProviderIndeterminateSize = @"kCGDataProviderIndeterminateSize";
const void *kCTFontDescriptorTextStyleAttribute = @"kCTFontDescriptorTextStyleAttribute";
const void *kLSQuarantineAgentBundleIdentifierKey = @"kLSQuarantineAgentBundleIdentifierKey";
const void *kLSQuarantineTypeKey = @"kLSQuarantineTypeKey";
const void *kLSQuarantineTypeWebDownload = @"kLSQuarantineTypeWebDownload";
const void *kSecAttrAccessibleAfterFirstUnlock = @"kSecAttrAccessibleAfterFirstUnlock";
const void *kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly = @"kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly";
const void *kSecAttrAlias = @"kSecAttrAlias";
const void *kSecAttrApplicationLabel = @"kSecAttrApplicationLabel";
const void *kSecAttrApplicationTag = @"kSecAttrApplicationTag";
const void *kSecAttrCreationDate = @"kSecAttrCreationDate";
const void *kSecAttrIsPermanent = @"kSecAttrIsPermanent";
const void *kSecAttrKeyClass = @"kSecAttrKeyClass";
const void *kSecAttrKeyClassPrivate = @"kSecAttrKeyClassPrivate";
const void *kSecAttrKeySizeInBits = @"kSecAttrKeySizeInBits";
const void *kSecAttrKeyType = @"kSecAttrKeyType";
const void *kSecAttrKeyTypeECSECPrimeRandom = @"kSecAttrKeyTypeECSECPrimeRandom";
const void *kSecAttrLabel = @"kSecAttrLabel";
const void *kSecAttrProtocol = @"kSecAttrProtocol";
const void *kSecAttrProtocolHTTPS = @"kSecAttrProtocolHTTPS";
const void *kSecAttrProtocolHTTP = @"kSecAttrProtocolHTTP";
const void *kSecAttrAuthenticationType = @"kSecAttrAuthenticationType";
const void *kSecAttrPort = @"kSecAttrPort";
const void *kSecAttrGeneric = @"kSecAttrGeneric";
const void *kSecAttrType = @"kSecAttrType";
const void *kSecAttrCreator = @"kSecAttrCreator";
const void *kSecAttrDescription = @"kSecAttrDescription";
const void *kSecAttrComment = @"kSecAttrComment";
const void *kSecAttrModificationDate = @"kSecAttrModificationDate";
const void *kSecAttrSynchronizableAny = @"kSecAttrSynchronizableAny";
const void *kSecAttrTokenID = @"kSecAttrTokenID";
const void *kSecAttrTokenIDSecureEnclave = @"kSecAttrTokenIDSecureEnclave";
const void *kSecClassIdentity = @"kSecClassIdentity";
const void *kSecCodeInfoUnique = @"kSecCodeInfoUnique";
const void *kSecKeyAlgorithmECDSASignatureMessageX962SHA256 = @"kSecKeyAlgorithmECDSASignatureMessageX962SHA256";
const void *kSecPrivateKeyAttrs = @"kSecPrivateKeyAttrs";
const void *kSecReturnAttributes = @"kSecReturnAttributes";
const void *kSecUseAuthenticationContext = @"kSecUseAuthenticationContext";
const void *kSecUseItemList = @"kSecUseItemList";
const void *kSecValueRef = @"kSecValueRef";
const void *kUTTypeMovie = @"kUTTypeMovie";
const void *kUTTypeWebArchive = @"kUTTypeWebArchive";

const double CATransform3DIdentity[16] = {1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1};
/* CATransform3D is 16 CGFloats; defined here because QuartzCore maps to Metal and these are plain math */
typedef struct { double m11,m12,m13,m14,m21,m22,m23,m24,m31,m32,m33,m34,m41,m42,m43,m44; } _MWCAT3D;
static _MWCAT3D mw_cat3d_identity(void) { _MWCAT3D t = {1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1}; return t; }
_MWCAT3D CATransform3DMakeScale(double sx, double sy, double sz) { _MWCAT3D t = mw_cat3d_identity(); t.m11 = sx; t.m22 = sy; t.m33 = sz; return t; }
_MWCAT3D CATransform3DMakeTranslation(double tx, double ty, double tz) { _MWCAT3D t = mw_cat3d_identity(); t.m41 = tx; t.m42 = ty; t.m43 = tz; return t; }
_MWCAT3D CATransform3DConcat(_MWCAT3D a, _MWCAT3D b) {
    _MWCAT3D r; double *ra = &r.m11, *pa = &a.m11, *pb = &b.m11;
    for (int i = 0; i < 4; i++) for (int j = 0; j < 4; j++) {
        double v = 0; for (int k = 0; k < 4; k++) v += pa[i*4 + k] * pb[k*4 + j];
        ra[i*4 + j] = v;
    }
    return r;
}
static int mw_cat3d_eq(_MWCAT3D a, _MWCAT3D b) { const double *x = &a.m11, *y = &b.m11; for (int i = 0; i < 16; i++) if (x[i] != y[i]) return 0; return 1; }
int CATransform3DIsIdentity(_MWCAT3D t) { return mw_cat3d_eq(t, mw_cat3d_identity()); }
int CATransform3DEqualToTransform(_MWCAT3D a, _MWCAT3D b) { return mw_cat3d_eq(a, b); }
const float NSURLSessionTaskPriorityDefault = 0.5f;
const float NSURLSessionTaskPriorityHigh = 1.0f;
const float NSURLSessionTaskPriorityLow = 0.25f;
const double NSViewNoIntrinsicMetric = -1.0;

const char *const APP_SANDBOX_READ = "com.apple.app-sandbox.read";
const char *const SANDBOX_BUILD_ID = "1";
const char *const SANDBOX_CHECK_NO_REPORT = "no-report";
const char *const SANDBOX_EXTENSION_CANONICAL = "com.apple.sandbox.extension.canonical";
const char *const SANDBOX_EXTENSION_NO_REPORT = "com.apple.sandbox.extension.no-report";
const char *const SANDBOX_EXTENSION_USER_INTENT = "com.apple.sandbox.extension.user-intent";
const char *const XPC_ACTIVITY_ALLOW_BATTERY = "AllowBattery";
const char *const XPC_ACTIVITY_CHECK_IN = "CheckIn";
const char *const XPC_ACTIVITY_GRACE_PERIOD = "GracePeriod";
const char *const XPC_ACTIVITY_INTERVAL = "Interval";
const char *const XPC_ACTIVITY_PRIORITY = "Priority";
const char *const XPC_ACTIVITY_PRIORITY_MAINTENANCE = "Maintenance";
const char *const XPC_ACTIVITY_RANDOM_INITIAL_DELAY = "RandomInitialDelay";
const char *const XPC_ACTIVITY_REPEATING = "Repeating";
const char *const XPC_ACTIVITY_REQUIRE_NETWORK_CONNECTIVITY = "RequireNetworkConnectivity";

/* Foundation data globals Safari binds from Foundation (double-deref scan, 2026-12-24; libSystem's
 * generated stub used to win the flat lookup and its code bytes became a bogus object pointer). */
const void *NSExtensionJavaScriptPreprocessingResultsKey = @"NSExtensionJavaScriptPreprocessingResultsKey";
const void *NSFileHFSTypeCode = @"NSFileHFSTypeCode";
const void *NSLinguisticTagDash = @"Dash";
const void *NSLinguisticTagOtherWord = @"OtherWord";
const void *NSLinguisticTagPunctuation = @"Punctuation";
const void *NSLinguisticTagSchemeNameTypeOrLexicalClass = @"NSLinguisticTagSchemeNameTypeOrLexicalClass";
const void *NSLinguisticTagSentenceTerminator = @"SentenceTerminator";
const void *NSLinguisticTagVerb = @"Verb";
const void *NSMetadataItemURLKey = @"NSMetadataItemURLKey";
const void *NSProgressEstimatedTimeKey = @"NSProgressEstimatedTimeKey";
const void *NSProgressFileDownloadingSourceURLKey = @"NSProgressFileDownloadingSourceURLKey";
const void *NSProgressFileIconOriginalRectKey = @"NSProgressFileIconOriginalRectKey";
const void *NSProgressFileLocationCanChangeKey = @"NSProgressFileLocationCanChangeKey";
const void *NSProgressFileOperationKindDecompressingAfterDownloading = @"NSProgressFileOperationKindDecompressingAfterDownloading";
const void *NSProgressFileOperationKindKey = @"NSProgressFileOperationKindKey";
const void *NSProgressFileURLKey = @"NSProgressFileURLKey";
const void *NSProgressThroughputKey = @"NSProgressThroughputKey";
const void *NSURLAuthenticationMethodOAuth = @"OAuth";
const void *NSURLCredentialStorageRemoveSynchronizableCredentials = @"NSURLCredentialStorageRemoveSynchronizableCredentials";
const void *NSURLProtectionSpaceFTPProxy = @"FTPProxy";
const void *NSURLProtectionSpaceSOCKSProxy = @"SOCKSProxy";
const void *NSUserActivityTypeBrowsingWeb = @"NSUserActivityTypeBrowsingWeb";
const void *NSUserNotificationDefaultSoundName = @"NSUserNotificationDefaultSoundName";
