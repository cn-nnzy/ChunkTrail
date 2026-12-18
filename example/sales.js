import { total } from './totals.js'
export const summary = () => 'Units sold today ' + total([12, 19, 22])
