package com.example.data

import kotlinx.coroutines.flow.Flow

class LogoRepository(private val logoDao: LogoDao) {
    val allLogos: Flow<List<LogoEntity>> = logoDao.getAllLogos()

    suspend fun getLogoById(id: Long): LogoEntity? = logoDao.getLogoById(id)

    suspend fun saveLogo(logo: LogoEntity): Long = logoDao.insertLogo(logo)

    suspend fun updateLogo(logo: LogoEntity) = logoDao.updateLogo(logo)

    suspend fun deleteLogo(id: Long) = logoDao.deleteLogoById(id)
}
