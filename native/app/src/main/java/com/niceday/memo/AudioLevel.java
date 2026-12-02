package com.niceday.memo;

import java.util.ArrayList;
import java.util.List;

/** Digital amplitude and lightweight FFT spectrum bands (zero third-party deps). */
public final class AudioLevel {
    private static final int FFT_SIZE = 256;
    private static final double[] HANN = new double[FFT_SIZE];
    private static final double[] COS_TABLE = new double[FFT_SIZE / 2];
    private static final double[] SIN_TABLE = new double[FFT_SIZE / 2];

    static {
        for (int i = 0; i < FFT_SIZE; i++) {
            HANN[i] = 0.5 * (1.0 - Math.cos(2.0 * Math.PI * i / (FFT_SIZE - 1)));
        }
        for (int i = 0; i < FFT_SIZE / 2; i++) {
            double angle = -2.0 * Math.PI * i / FFT_SIZE;
            COS_TABLE[i] = Math.cos(angle);
            SIN_TABLE[i] = Math.sin(angle);
        }
    }

    private AudioLevel() {}

    public static double dbfs(long sumSquares, int count) {
        if (count <= 0 || sumSquares <= 0) return -90;
        return Math.max(-90, Math.min(0, 10 * Math.log10((double) sumSquares / count / (32768.0 * 32768.0))));
    }

    /**
     * Computes [bandCount] logarithmically spaced magnitude bands (0.0..1.0)
     * from a 16 kHz PCM frame using an in-place 256-point Radix-2 FFT.
     */
    public static List<Double> spectrumBands(short[] samples, int count, int bandCount) {
        List<Double> out = new ArrayList<>(bandCount);
        if (samples == null || count <= 0 || bandCount <= 0) {
            for (int i = 0; i < bandCount; i++) out.add(0.0);
            return out;
        }
        double[] re = new double[FFT_SIZE];
        double[] im = new double[FFT_SIZE];
        int start = Math.max(0, count - FFT_SIZE);
        int len = Math.min(count, FFT_SIZE);
        for (int i = 0; i < len; i++) {
            re[i] = (samples[start + i] / 32768.0) * HANN[i];
        }

        // Bit-reversal permutation
        for (int i = 1, j = 0; i < FFT_SIZE; i++) {
            int bit = FFT_SIZE >> 1;
            for (; (j & bit) != 0; bit >>= 1) {
                j ^= bit;
            }
            j ^= bit;
            if (i < j) {
                double tr = re[i]; re[i] = re[j]; re[j] = tr;
            }
        }

        // Iterative Cooley-Tukey Radix-2 FFT
        for (int size = 2; size <= FFT_SIZE; size <<= 1) {
            int half = size >> 1;
            int step = FFT_SIZE / size;
            for (int i = 0; i < FFT_SIZE; i += size) {
                for (int j = 0, k = 0; j < half; j++, k += step) {
                    double wr = COS_TABLE[k];
                    double wi = SIN_TABLE[k];
                    int even = i + j;
                    int odd = even + half;
                    double tr = wr * re[odd] - wi * im[odd];
                    double ti = wr * im[odd] + wi * re[odd];
                    re[odd] = re[even] - tr;
                    im[odd] = im[even] - ti;
                    re[even] += tr;
                    im[even] += ti;
                }
            }
        }

        // Map positive frequency bins [1..120] (~62 Hz .. 7500 Hz) onto logarithmic bands
        int minBin = 1;
        int maxBin = 120;
        double logRatio = Math.log((double) maxBin / minBin);
        for (int b = 0; b < bandCount; b++) {
            int bStart = (int) Math.floor(minBin * Math.exp(logRatio * b / bandCount));
            int bEnd = (int) Math.ceil(minBin * Math.exp(logRatio * (b + 1) / bandCount));
            if (bEnd <= bStart) bEnd = bStart + 1;
            if (bEnd > maxBin) bEnd = maxBin;
            double sum = 0.0;
            int n = 0;
            for (int k = bStart; k < bEnd; k++) {
                double mag = Math.hypot(re[k], im[k]) / (FFT_SIZE * 0.25);
                sum += mag;
                n++;
            }
            double avg = n > 0 ? sum / n : 0.0;
            // Gentle vocal tilt: lift mid-high consonants slightly so outer bands stay lively
            double tilt = 1.0 + 0.55 * ((double) b / Math.max(1, bandCount - 1));
            double db = 20.0 * Math.log10(Math.max(1e-6, avg * tilt));
            double norm = Math.max(0.0, Math.min(1.0, (db + 56.0) / 48.0));
            out.add(Math.pow(norm, 0.85));
        }
        return out;
    }
}
