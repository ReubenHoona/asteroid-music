/*
 * Copyright (C) 2026 eos-mainline contributors
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * R16 c-apps: the crown's volume steps of Media controls (src/media.js crownFeed, clamp01,
 * volumeIcon; src/CrownVolume.qml feed), which no other test calls: the rules CrownVolume.qml's
 * header states (1.75 px per count, the pixels add up while events are at most 200 ms apart, a
 * change every 48 px of round(px x max(maxSteps x 0.001, 1/48)) steps) and that the level never
 * leaves 0..1 however fast the crown turns. Times are given, never read from the clock. Nothing
 * plays: no player, no D-Bus. Run with any qmltestrunner of the image (org.asteroid.controls of the
 * rootfs for CrownVolume.qml), e.g. wearimpl/r16/c-apps/run-r16.sh.
 */

import QtQuick
import QtTest
import "../src"
import "../src/media.js" as Media

TestCase {
    name: "R16CrownVolume"

    CrownVolume {
        id: crown
        wheelEnabled: false
        property var levels: []
        onStepped: function (level, steps) { levels.push(level); volume = level }
    }

    function fresh() {
        return { sum: 0, last: -1 }
    }

    function test_01_constants() {
        compare(Media.CROWN_STEP_PX, 48)
        compare(Media.CROWN_GAP_MS, 200)
        compare(Media.CROWN_PX_PER_COUNT, 1.75)
    }

    // under 48 px nothing; at 48 px one step of 20; the sum starts again after a step
    function test_02_threshold() {
        var st = fresh()
        compare(Media.crownFeed(st, 24, 1000, 1.75, 20), 0)        // one detent: 42 px
        compare(st.sum, 42)
        compare(Media.crownFeed(st, 4, 1050, 1.75, 20), 1)         // 49 px
        compare(st.sum, 0)
        compare(Media.crownFeed(st, 27, 1100, 1.0, 20), 0)         // 27 px after the step
        st = fresh()
        compare(Media.crownFeed(st, 48, 0, 1.0, 20), 1)
    }

    // a pause longer than 200 ms starts the sum again; exactly 200 ms does not
    function test_03_gap() {
        var st = fresh()
        compare(Media.crownFeed(st, 40, 1000, 1.0, 20), 0)
        compare(Media.crownFeed(st, 40, 1201, 1.0, 20), 0)         // 201 ms: 40 px again
        compare(st.sum, 40)
        compare(Media.crownFeed(st, 8, 1401, 1.0, 20), 1)          // 200 ms: 48 px
    }

    // the other way: down; turning back and forth inside one gesture cancels out
    function test_04_direction() {
        var st = fresh()
        compare(Media.crownFeed(st, -48, 0, 1.0, 20), -1)
        st = fresh()
        compare(Media.crownFeed(st, 40, 0, 1.0, 20), 0)
        compare(Media.crownFeed(st, -40, 50, 1.0, 20), 0)
        compare(st.sum, 0)
    }

    // a fast spin in one event: several steps at once; more steps on a finer phone volume
    function test_05_fast_spin_and_fine_steps() {
        var st = fresh()
        compare(Media.crownFeed(st, 240, 0, 1.0, 20), 5)
        st = fresh()
        compare(Media.crownFeed(st, 48, 0, 1.0, 1000), 48)
    }

    // the level stays in 0..1 and the badge follows it
    function test_06_clamp_and_icon() {
        compare(Media.clamp01(-0.2), 0)
        compare(Media.clamp01(1.3), 1)
        compare(Media.clamp01(0.45), 0.45)
        compare(Media.volumeIcon(0), "ms-volume_off")
        compare(Media.volumeIcon(-0.1), "ms-volume_off")
        compare(Media.volumeIcon(0.5), "ms-volume_down")
        compare(Media.volumeIcon(1), "ms-volume_up")
        compare(Media.volumeIcon(1.2), "ms-volume_up")
    }

    // CrownVolume: at 95 % a fast spin up ends at 100 %, never above; down from 5 % ends at 0
    function test_07_crown_never_leaves_0_to_1() {
        crown.levels = []
        crown.volume = 0.95
        compare(crown.feed(600, 10000), 22)                         // 1050 px: 22 steps of 20
        compare(crown.volume, 1)
        compare(crown.feed(600, 10050), 22)
        compare(crown.volume, 1)
        crown.volume = 0.05
        compare(crown.feed(-600, 20000), -22)
        compare(crown.volume, 0)
        for (var i = 0; i < crown.levels.length; i++)
            verify(crown.levels[i] >= 0 && crown.levels[i] <= 1, "level " + crown.levels[i])
        // a slow single detent: no change, no signal
        var before = crown.levels.length
        crown.volume = 0.5
        compare(crown.feed(24, 30000), 0)
        compare(crown.levels.length, before)
        compare(crown.volume, 0.5)
    }
}
