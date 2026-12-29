import 'package:flutter/material.dart';

import 'studio_media_view.dart';

class VideosScreen extends StatelessWidget {
  const VideosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الفيديوهات والمونتاج'),
      ),
      body: const Padding(
        padding: EdgeInsets.only(bottom: 84),
        child: DeviceVideosView(),
      ),
    );
  }
}
