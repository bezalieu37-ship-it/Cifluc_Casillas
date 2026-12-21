import React, { useState } from 'react';
import { View, StyleSheet } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useTheme } from '../contexts/ThemeContext';

// Componente de Banner Ad para AdMob
// INSTRUÇÕES PARA ATIVAR:
// 1. Crie conta no AdMob: https://admob.google.com
// 2. Crie um app no AdMob e pegue o App ID + Banner Ad Unit ID
// 3. Adicione o plugin em app.json:
//    ["react-native-google-mobile-ads", { "androidAppId": "ca-app-pub-XXXXX", "iosAppId": "ca-app-pub-XXXXX" }]
// 4. Roda: npx expo prebuild --clean && npx expo run:android
// 5. Troque os IDs abaixo pelos IDs reais do AdMob

let BannerAd, BannerAdSize, TestIds;
let adsAvailable = false;

try {
  const ads = require('react-native-google-mobile-ads');
  BannerAd = ads.BannerAd;
  BannerAdSize = ads.BannerAdSize;
  TestIds = ads.TestIds;
  adsAvailable = true;
} catch (e) {
  // SDK de ads não está disponível (não instalado ou não configurado)
  adsAvailable = false;
}

// IDs de TESTE — só funcionam com o plugin ativo
// Trocar pelos IDs REAIS do AdMob quando publicar
const ADMOB_BANNER_ID = adsAvailable ? TestIds.BANNER : null;

export default function AdBanner() {
  const { theme } = useTheme();
  const insets = useSafeAreaInsets();
  const [adError, setAdError] = useState(false);

  // Se o SDK não está disponível, não mostra nada
  if (!adsAvailable || !ADMOB_BANNER_ID || adError) return null;

  return (
    <View
      style={[
        styles.container,
        {
          backgroundColor: theme.bg,
          paddingBottom: Math.max(insets.bottom, 8),
        },
      ]}
    >
      <BannerAd
        unitId={ADMOB_BANNER_ID}
        size={BannerAdSize.SMART_BANNER}
        onAdFailedToLoad={() => setAdError(true)}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    alignItems: 'center',
    justifyContent: 'center',
    borderTopWidth: 1,
    borderTopColor: '#161616',
    paddingVertical: 4,
  },
});
