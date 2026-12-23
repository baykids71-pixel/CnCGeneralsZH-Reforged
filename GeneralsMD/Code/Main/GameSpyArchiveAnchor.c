/*
 * Zero Hour Reforged iOS: anchor member for the upstream GameSpy aggregate archive.
 *
 * GamespySDK combines its component OBJECT libraries in a source-less STATIC target.
 * Xcode does not emit the expected libgamespy.a for that empty target. This harmless
 * translation unit gives the aggregate archive one real member; the GameSpy component
 * objects continue to be supplied by the SDK's existing target dependencies.
 */
void zhr_gamespy_archive_anchor(void)
{
}
