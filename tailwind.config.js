/** @type {import('tailwindcss').Config} */
module.exports = {
  content: [
    "./src/**/*.{html,ts}",
  ],
  theme: {
    extend: {
      colors: {
        olive: '#6F7A48',
        'olive-ink': '#3D4529',
        gold: '#C6AA36',
        earth: '#9A774F',
        sand: '#AA8F65',
        terracotta: '#D14D3C',
        cream: '#F9F8F6',
        ink: '#2A2E22',
      },
      fontFamily: {
        display: ['Piazzolla', 'Georgia', 'Cambria', 'serif'],
      },
    },
  },
  plugins: [],
}
