jest.mock('expo/config-plugins', () => ({
  withAndroidManifest: (config, action) => action(config),
}));

const withRemoveForegroundServices = require('../withRemoveForegroundServices');

test('removes legacy storage permissions and expo-audio services during manifest merge', () => {
  const config = {
    modResults: {
      manifest: {
        $: {},
        'uses-permission': [
          { $: { 'android:name': 'android.permission.READ_EXTERNAL_STORAGE' } },
          { $: { 'android:name': 'android.permission.INTERNET' } },
        ],
        application: [{ service: [{ $: { 'android:name': 'example.OtherService' } }] }],
      },
    },
  };

  withRemoveForegroundServices(config);
  withRemoveForegroundServices(config);

  const { manifest } = config.modResults;
  for (const name of ['android.permission.READ_EXTERNAL_STORAGE', 'android.permission.WRITE_EXTERNAL_STORAGE']) {
    expect(manifest['uses-permission'].filter((item) => item.$['android:name'] === name)).toEqual([
      { $: { 'android:name': name, 'tools:node': 'remove' } },
    ]);
  }
  expect(manifest['uses-permission']).toContainEqual({ $: { 'android:name': 'android.permission.INTERNET' } });
  for (const name of ['expo.modules.audio.service.AudioControlsService', 'expo.modules.audio.service.AudioRecordingService']) {
    expect(manifest.application[0].service.filter((item) => item.$['android:name'] === name)).toEqual([
      { $: { 'android:name': name, 'tools:node': 'remove' } },
    ]);
  }
  expect(manifest.application[0].service).toContainEqual({ $: { 'android:name': 'example.OtherService' } });
});
