package com.example.data

import android.content.Context
import androidx.room.Database
import androidx.room.Room
import androidx.room.RoomDatabase

@Database(entities = [LogoEntity::class], version = 1, exportSchema = false)
abstract class LogoDatabase : RoomDatabase() {
    abstract fun logoDao(): LogoDao

    companion object {
        @Volatile
        private var INSTANCE: LogoDatabase? = null

        fun getDatabase(context: Context): LogoDatabase {
            return INSTANCE ?: synchronized(this) {
                val instance = Room.databaseBuilder(
                    context.applicationContext,
                    LogoDatabase::class.java,
                    "logos_database"
                ).fallbackToDestructiveMigration().build()
                INSTANCE = instance
                instance
            }
        }
    }
}
