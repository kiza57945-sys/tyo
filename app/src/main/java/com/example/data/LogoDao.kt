package com.example.data

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.Update
import kotlinx.coroutines.flow.Flow

@Dao
interface LogoDao {
    @Query("SELECT * FROM saved_logos ORDER BY updatedAt DESC")
    fun getAllLogos(): Flow<List<LogoEntity>>

    @Query("SELECT * FROM saved_logos WHERE id = :id LIMIT 1")
    suspend fun getLogoById(id: Long): LogoEntity?

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertLogo(logo: LogoEntity): Long

    @Update
    suspend fun updateLogo(logo: LogoEntity)

    @Query("DELETE FROM saved_logos WHERE id = :id")
    suspend fun deleteLogoById(id: Long)
}
