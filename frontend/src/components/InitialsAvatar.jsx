import { avatarPalette, initialsFromName } from '../lib/format'

const SIZES = {
  sm: 'h-9 w-9 text-xs',
  md: 'h-11 w-11 text-sm',
  lg: 'h-14 w-14 text-base',
  xl: 'h-16 w-16 text-lg',
}

export default function InitialsAvatar({ name, userId, size = 'md', className = '' }) {
  return (
    <div
      aria-hidden="true"
      className={`inline-flex shrink-0 items-center justify-center rounded-2xl font-semibold ring-1 ring-inset select-none ${SIZES[size] ?? SIZES.md} ${avatarPalette(userId || name)} ${className}`}
    >
      {initialsFromName(name)}
    </div>
  )
}
