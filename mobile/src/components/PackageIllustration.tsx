import React from 'react';
import Svg, { Polygon, G, Path } from 'react-native-svg';

interface BoxProps {
  x: number;
  y: number;
  s: number;
  top: string;
  left: string;
  right: string;
  tape?: string;
}

function IsoBox({ x, y, s, top, left, right, tape }: BoxProps) {
  const w = s;
  const h = s * 0.55;
  const d = s * 0.9;
  return (
    <G transform={`translate(${x} ${y})`}>
      <Polygon points={`${w},0 ${2 * w},${h} ${w},${2 * h} 0,${h}`} fill={top} />
      <Polygon points={`0,${h} ${w},${2 * h} ${w},${2 * h + d} 0,${h + d}`} fill={left} />
      <Polygon points={`${2 * w},${h} ${w},${2 * h} ${w},${2 * h + d} ${2 * w},${h + d}`} fill={right} />
      {tape ? (
        <Polygon
          points={`${w * 0.78},${h * 0.22} ${w * 1.22},${h * 0.22 + h * 0.22} ${w * 1.78},${h * 1.78 - h * 0.22} ${w * 1.34},${h * 1.78 - h * 0.66}`}
          fill={tape}
          opacity={0.55}
        />
      ) : null}
    </G>
  );
}

/** Illustrazione pacchi isometrica in stile riferimento (hero card arancione). */
export function PackageIllustration({ width = 150, height = 120 }: { width?: number; height?: number }) {
  return (
    <Svg width={width} height={height} viewBox="0 0 170 135">
      <IsoBox x={78} y={8} s={40} top="#FFE2CC" left="#F6C39C" right="#E9A878" tape="#FFD9BF" />
      <IsoBox x={18} y={44} s={40} top="#FFD2B0" left="#F2B183" right="#E0955F" tape="#FFE3CF" />
      <IsoBox x={80} y={62} s={42} top="#FFF0E2" left="#F9CBA8" right="#EDB285" tape="#FFDDC4" />
    </Svg>
  );
}

/** Icona pacco isometrica piccola per le card della lista. */
export function BoxIcon({ size = 24, color = '#FF7A3D' }: { size?: number; color?: string }) {
  return (
    <Svg width={size} height={size} viewBox="0 0 24 24">
      <Path d="M12 2.5 21 7.3v9.4L12 21.5 3 16.7V7.3L12 2.5Z" fill="none" stroke={color} strokeWidth={1.5} strokeLinejoin="round" />
      <Path d="M3.3 7.4 12 12l8.7-4.6M12 12v9.2" fill="none" stroke={color} strokeWidth={1.5} strokeLinejoin="round" />
      <Path d="m7.6 4.9 8.8 4.7" fill="none" stroke={color} strokeWidth={1.5} strokeLinecap="round" />
    </Svg>
  );
}

export function RelayLogo({ size = 96 }: { size?: number }) {
  return (
    <Svg width={size} height={size} viewBox="0 0 120 120">
      <IsoBox x={22} y={18} s={38} top="#FF8547" left="#FF6B2C" right="#D6501A" />
    </Svg>
  );
}
