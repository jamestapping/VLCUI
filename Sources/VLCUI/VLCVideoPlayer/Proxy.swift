import SwiftUI

#if os(macOS)
import AppKit
#else
import UIKit
#endif

import VLCKit

public extension VLCVideoPlayer {

    class Proxy: ObservableObject {

        weak var mediaPlayer: VLCMediaPlayer?
        weak var videoPlayerView: UIVLCVideoPlayerView?

        #if !os(macOS)
        /// Called instead of playing or pausing directly when the user uses the
        /// Picture in Picture controls. `true` means play.
        public var onPictureInPicturePlaybackRequest: ((Bool) -> Void)?

        /// Set once (by `UIVLCVideoPlayerView.handlePictureInPictureReady`)
        /// after VLCKit itself decides PiP is actually usable for the
        /// current media — never assume it's non-nil, and never cache this
        /// across a `playNewMedia` call, since a new `VLCMediaPlayer` means
        /// VLCKit hands back a new controller (or none yet) once ready
        /// again.
        var pictureInPictureController: VLCPictureInPictureWindowControlling? {
            didSet { isPictureInPictureAvailable = pictureInPictureController != nil }
        }

        /// Whether `startPictureInPicture()` can be called right now.
        /// Driven entirely by VLCKit's own readiness callback — there is no
        /// separate app-side capability check to perform first.
        @Published public private(set) var isPictureInPictureAvailable: Bool = false
        #endif

        @MainActor
        private var thumbnailHandlers = Set<ThumbnailHandler>()

        public init() {
            self.mediaPlayer = nil
            self.videoPlayerView = nil
        }

        /// Play the current media.
        public func play() {
            mediaPlayer?.play()
        }

        /// Pause the current media.
        public func pause() {
            mediaPlayer?.pause()
        }

        /// Stop the current media.
        public func stop() {
            videoPlayerView?.stopRequested = true
            #if !os(macOS)
            // Closes the PiP window along with the stream.
            DispatchQueue.main.async { [weak self] in
                self?.pictureInPictureController?.stopPictureInPicture()
            }
            #endif
            mediaPlayer?.stop()
        }

        /// Jump forward a given amount of seconds.
        @available(iOS, deprecated: 16.0, message: "Use `Duration` typed functions instead")
        @available(tvOS, deprecated: 16.0, message: "Use `Duration` typed functions instead")
        @available(macOS, deprecated: 13.0, message: "Use `Duration` typed functions instead")
        public func jumpForward(_ seconds: Int) {
            let remainingTime = -(mediaPlayer?.remainingTime?.intValue ?? 0)

            guard remainingTime > 0 else { return }

            if remainingTime < seconds.asInt32 * 1000 {
                mediaPlayer?.time = mediaPlayer?.media?.length ?? VLCTime(int: 0)
            } else {
                mediaPlayer?.jumpForward(Double(seconds))
            }
        }

        /// Jump backward a given amount of seconds.
        @available(iOS, deprecated: 16.0, message: "Use `Duration` typed functions instead")
        @available(tvOS, deprecated: 16.0, message: "Use `Duration` typed functions instead")
        @available(macOS, deprecated: 13.0, message: "Use `Duration` typed functions instead")
        public func jumpBackward(_ seconds: Int) {
            let currentTime = mediaPlayer?.time.intValue ?? 0

            if seconds.asInt32 > currentTime {
                mediaPlayer?.time = VLCTime(int: 0)
            } else {
                mediaPlayer?.jumpBackward(Double(seconds))
            }
        }

        /// Jump forward a given duration.
        @available(iOS 16.0, macOS 13.0, tvOS 16.0, *)
        public func jumpForward(_ seconds: Duration) {
            let remainingTime = Duration.milliseconds(-(mediaPlayer?.remainingTime?.intValue ?? 0))

            guard remainingTime > .zero else { return }

            if remainingTime < seconds {
                mediaPlayer?.time = mediaPlayer?.media?.length ?? VLCTime(int: 0)
            } else {
                mediaPlayer?.jumpForward(Double(seconds.components.seconds))
            }
        }

        /// Jump backward a given duration.
        @available(iOS 16.0, macOS 13.0, tvOS 16.0, *)
        public func jumpBackward(_ seconds: Duration) {
            let currentTime = Duration.milliseconds(mediaPlayer?.time.intValue ?? 0)

            if seconds > currentTime {
                mediaPlayer?.time = VLCTime(int: 0)
            } else {
                mediaPlayer?.jumpBackward(Double(seconds.components.seconds))
            }
        }

        /// Go to the next frame.
        ///
        /// - Important: media will be paused.
        public func gotoNextFrame() {
            mediaPlayer?.gotoNextFrame()
        }

        /// Set the subtitle track index
        ///
        /// - Important: If there is no valid track with the given index, the track will default to disabled.
        public func setSubtitleTrack(_ index: ValueSelector<Int>) {
            guard let mediaPlayer else { return }
            let newTrackIndex = mediaPlayer.subtitleTrackIndex(from: index)
            mediaPlayer.selectSubtitleTrackIndex(newTrackIndex)
        }

        /// Set the audio track index.
        ///
        /// - Important: If there is no valid track with the given index, the track will default to disabled.
        public func setAudioTrack(_ index: ValueSelector<Int>) {
            guard let mediaPlayer else { return }
            let newTrackIndex = mediaPlayer.audioTrackIndex(from: index)
            mediaPlayer.selectAudioTrackIndex(newTrackIndex)
        }

        /// Set the subtitle delay
        @available(iOS, deprecated: 16.0, message: "Use `Duration` typed functions instead")
        @available(tvOS, deprecated: 16.0, message: "Use `Duration` typed functions instead")
        @available(macOS, deprecated: 13.0, message: "Use `Duration` typed functions instead")
        public func setSubtitleDelay(_ interval: TimeSelector) {
            let delay = interval.asTicks * 1000
            mediaPlayer?.currentVideoSubTitleDelay = delay
        }

        /// Set the audio delay
        @available(iOS, deprecated: 16.0, message: "Use `Duration` typed functions instead")
        @available(tvOS, deprecated: 16.0, message: "Use `Duration` typed functions instead")
        @available(macOS, deprecated: 13.0, message: "Use `Duration` typed functions instead")
        public func setAudioDelay(_ interval: TimeSelector) {
            let delay = interval.asTicks * 1000
            mediaPlayer?.currentAudioPlaybackDelay = delay
        }

        /// Set the player rate
        public func setRate(_ rate: ValueSelector<Float>) {
            guard let mediaPlayer else { return }
            let newRate = mediaPlayer.rate(from: rate)
            mediaPlayer.fastForward(atRate: newRate)
        }

        /// Set the player time.
        @available(iOS, deprecated: 16.0, message: "Use `Duration` typed functions instead")
        @available(tvOS, deprecated: 16.0, message: "Use `Duration` typed functions instead")
        @available(macOS, deprecated: 13.0, message: "Use `Duration` typed functions instead")
        public func setTime(_ time: TimeSelector) {
            guard let mediaPlayer,
                  let media = mediaPlayer.media else { return }

            guard time.asTicks >= 0 && time.asTicks <= media.length.intValue else { return }
            mediaPlayer.time = VLCTime(int: time.asTicks.asInt32)
        }

        /// Set the subtitle delay
        @available(iOS 16.0, macOS 13.0, tvOS 16.0, *)
        public func setSubtitleDelay(_ seconds: Duration) {
            mediaPlayer?.currentVideoSubTitleDelay = Int(seconds.microseconds)
        }

        /// Set the audio delay
        @available(iOS 16.0, macOS 13.0, tvOS 16.0, *)
        public func setAudioDelay(_ seconds: Duration) {
            mediaPlayer?.currentAudioPlaybackDelay = Int(seconds.microseconds)
        }

        /// Set the player time.
        @available(iOS 16.0, macOS 13.0, tvOS 16.0, *)
        public func setSeconds(_ seconds: Duration) {
            guard let mediaPlayer,
                  let media = mediaPlayer.media else { return }

            guard seconds <= media.duration else { return }

            mediaPlayer.time = VLCTime(int: Int32(seconds.milliseconds))
        }

        #if !os(macOS)
        /// Aspect fill depending on the video's content size and the view's bounds, based
        /// on the given percentage of completion.
        public func aspectFill(_ percentage: Float) {
            videoPlayerView?.setAspectFill(with: percentage)
        }

        /// Set the media subtitle size
        ///
        /// - Important: Due to VLCKit, a given size does not accurately represent a font size and magnitudes are inverted.
        /// Larger values indicate a smaller font and smaller values indicate a larger font.
        public func setSubtitleSize(_ size: ValueSelector<Int>) {
            mediaPlayer?.setSubtitleSize(size)
        }

        /// Set the subtitle font using the font name of the given `UIFont`.
        public func setSubtitleFont(_ font: ValueSelector<_PlatformFont>) {
            mediaPlayer?.setSubtitleFont(font)
        }

        /// Set the subtitle font using the given font name.
        public func setSubtitleFont(_ fontName: String) {
            mediaPlayer?.setSubtitleFont(fontName)
        }

        /// Set the subtitle font color using the RGB values of the given `UIColor`.
        public func setSubtitleColor(_ color: ValueSelector<_PlatformColor>) {
            mediaPlayer?.setSubtitleColor(color)
        }

        /// Starts system Picture in Picture for the current media, if
        /// `isPictureInPictureAvailable` is true. A no-op otherwise — there's
        /// nothing to start before VLCKit has reported it's ready.
        public func startPictureInPicture() {
            pictureInPictureController?.startPictureInPicture()
        }

        /// Stops system Picture in Picture if it's currently active.
        public func stopPictureInPicture() {
            pictureInPictureController?.stopPictureInPicture()
        }

        /// Must be called whenever playback state or media info changes
        /// while PiP might be showing, so its overlay (play/pause, scrubber)
        /// stays in sync. `UIVLCVideoPlayerView`'s existing tick/state
        /// callbacks are the natural place to drive this from.
        public func invalidatePictureInPicturePlaybackState() {
            pictureInPictureController?.invalidatePlaybackState()
        }
        #endif

        /// Add a playback child.
        public func addPlaybackChild(_ child: PlaybackChild) {
            mediaPlayer?.addPlaybackSlave(child.url, type: child.type.asVLCSlaveType, enforce: child.enforce)
        }

        /// Play new media given a configuration.
        public func playNewMedia(_ newConfiguration: Configuration) {
            videoPlayerView?.setupVLCMediaPlayer(with: newConfiguration)
        }

        /// Saves a snapshot of the current media.
        /// File names are automatically generated by VLCKit.
        ///
        /// - Parameter atPath: The directory path where the snapshot will be saved.
        public func saveSnapshot(atPath path: String) {
            guard let mediaPlayer else { return }

            let videoSize = mediaPlayer.videoSize

            mediaPlayer.saveVideoSnapshot(
                at: path,
                withWidth: Int32(videoSize.width),
                andHeight: Int32(videoSize.height)
            )
        }

        /// Starts the recording process.
        ///
        /// - Parameter atPath: The directory path where the recording will be saved
        public func startRecording(atPath path: String) {
            mediaPlayer?.startRecording(atPath: path)
        }

        /// Stops the recording process.
        public func stopRecording() {
            mediaPlayer?.stopRecording()
        }

        /// Fetches a thumbnail image from the media at the given position.
        ///
        /// - Parameter position: The position in the media to take the snapshot at, as a percentage (0.0 to 1.0).
        /// - Parameter size: The size of the image to be captured.
        /// - Returns: `NSImage` or `UIImage` of the thumbnail.
        /// - Throws: `VLCVideoPlayer.ThumbnailError` if an error occurs.
        @MainActor
        public func fetchThumbnail(position: Float, size: CGSize) async throws(ThumbnailError) -> _PlatformImage {
            guard let media = mediaPlayer?.media else {
                throw ThumbnailError.noMedia
            }

            return try await withCheckedContinuation { continuation in

                let handler = ThumbnailHandler(
                    continuation: continuation
                ) { [weak self] handler in
                    self?.thumbnailHandlers.remove(handler)
                }

                let thumbnailer = VLCMediaThumbnailer(
                    media: media,
                    andDelegate: handler
                )

                self.thumbnailHandlers.insert(handler)

                thumbnailer.snapshotPosition = position
                thumbnailer.thumbnailWidth = size.width
                thumbnailer.thumbnailHeight = size.height

                thumbnailer.fetchThumbnail()
            }.get()
        }

        /// Set the video aspect ratio
        ///
        /// - Parameter ratio: The aspect ratio to set using an `AspectRatio` value.
        public func setAspectRatio(_ ratio: VLCVideoPlayer.AspectRatio) {
            guard ratio != .default else {
                mediaPlayer?.videoAspectRatio = nil
                return
            }

            // VLCKit 4.0 changed `videoAspectRatio` from a raw C string
            // pointer to a plain Swift String — no more manual
            // withCString/UnsafeMutablePointer bridging needed.
            mediaPlayer?.videoAspectRatio = ratio.rawValue
        }
    }
}
