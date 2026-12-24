# Room (used by WorkManager, pulled in by the ads and maps SDKs) creates its
# generated *_Impl database class by reflection. Without this, R8 strips the
# constructor and release builds crash at launch:
# "Failed to create an instance of androidx.work.impl.WorkDatabase".
-keep class * extends androidx.room.RoomDatabase { <init>(); }
