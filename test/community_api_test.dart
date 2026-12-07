import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/community_api.dart';
void main(){
  test('community URL requires HTTPS except local development',(){
    expect(CommunityApi.validUrl('https://example.com'),isTrue);
    expect(CommunityApi.validUrl('http://127.0.0.1:8765'),isTrue);
    expect(CommunityApi.validUrl('http://example.com'),isFalse);
    expect(CommunityApi.validUrl('https://user:password@example.com'),isFalse);
    expect(CommunityApi.validUrl('https://example.com?secret=abc'),isFalse);
  });
}
