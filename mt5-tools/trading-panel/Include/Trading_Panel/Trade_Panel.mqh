#include <Controls\Button.mqh>
#include <Controls\Dialog.mqh>
#include <Controls\Edit.mqh>
#include <Controls\Label.mqh>
#include <Indicator\ATR_Indicator.mqh>
#include <Indicator\EMA_Indicator.mqh>
#include <Trading\Strategy_Input.mqh>
#include <Trading_Panel\Trade.mqh>

#define BUTTON_MAIN "BUTTON_MAIN"
#define BUTTON_HEADER "BUTTON_HEADER"
#define BUTTON_X "BUTTON_X"

#define BUTTON_BRKO "BUTTON_BRKO"
#define BUTTON_GRID "BUTTON_GRID"
#define BUTTON_MARKET "BUTTON_MARKET"
#define BUTTON_ORDER "BUTTON_ORDER"
#define BUTTON_POSITION "BUTTON_POSITION"
#define BUTTON_LIMIT "BUTTON_LIMIT"

// BRKO
#define BUTTON_B_ORDER "BUTTON_B_ORDER"

#define EDIT_B_NAME "EDIT_B_NAME"
#define EDIT_B_EXIT "EDIT_B_EXIT"
#define EDIT_B_COUNT "EDIT_B_COUNT"
#define EDIT_B_RADIUS "EDIT_B_RADIUS"
#define EDIT_B_STOP "EDIT_B_STOP"
#define EDIT_B_VOLUME "EDIT_B_VOLUME"

#define LABEL_B_NAME "LABEL_B_NAME"
#define LABEL_B_EXIT "LABEL_B_EXIT"
#define LABEL_B_COUNT "LABEL_B_COUNT"
#define LABEL_B_RADIUS "LABEL_B_RADIUS"
#define LABEL_B_STOP "LABEL_B_STOP"
#define LABEL_B_VOLUME "LABEL_B_VOLUME"

// Grid
#define BUTTON_CAL "BUTTON_CAL"
#define BUTTON_BUY "BUTTON_BUY"
#define BUTTON_SELL "BUTTON_SELL"

#define EDIT_COUNT "EDIT_COUNT"
#define EDIT_PREFIX "EDIT_PREFIX"
#define EDIT_PRICE_MAX "EDIT_PRICE_MAX"
#define EDIT_PRICE_MIN "EDIT_PRICE_MIN"
#define EDIT_PRICE_STOP "EDIT_PRICE_STOP"
#define EDIT_VOLUME "EDIT_VOLUME"

#define LABEL_COUNT "LABEL_COUNT"
#define LABEL_PREFIX "LABEL_PREFIX"
#define LABEL_PRICE_MAX "LABEL_PRICE_MAX"
#define LABEL_PRICE_MIN "LABEL_PRICE_MIN"
#define LABEL_PRICE_STOP "LABEL_PRICE_STOP"
#define LABEL_VOLUME "LABEL_VOLUME"

// Limit
#define BUTTON_L_BUY "BUTTON_L_BUY"
#define BUTTON_L_SELL "BUTTON_L_SELL"

#define EDIT_L_EXIT "EDIT_L_EXIT"
#define EDIT_L_COUNT "EDIT_L_COUNT"
#define EDIT_L_NAME "EDIT_L_NAME"
#define EDIT_L_OPEN "EDIT_L_OPEN"
#define EDIT_L_STOP "EDIT_L_STOP"
#define EDIT_L_VOLUME "EDIT_L_VOLUME"

#define LABEL_L_EXIT "LABEL_L_EXIT"
#define LABEL_L_COUNT "LABEL_L_COUNT"
#define LABEL_L_NAME "LABEL_L_NAME"
#define LABEL_L_OPEN "LABEL_L_OPEN"
#define LABEL_L_STOP "LABEL_L_STOP"
#define LABEL_L_VOLUME "LABEL_L_VOLUME"

// Market
#define BUTTON_M_BUY "BUTTON_M_BUY"
#define BUTTON_M_INFO "BUTTON_M_INFO"
#define BUTTON_M_SELL "BUTTON_M_SELL"

#define EDIT_M_EXIT "EDIT_M_EXIT"
#define EDIT_M_COUNT "EDIT_M_COUNT"
#define EDIT_M_NAME "EDIT_M_NAME"
#define EDIT_M_STOP "EDIT_M_STOP"
#define EDIT_M_VOLUME "EDIT_M_VOLUME"

#define LABEL_M_EXIT "LABEL_M_EXIT"
#define LABEL_M_COUNT "LABEL_M_COUNT"
#define LABEL_M_NAME "LABEL_M_NAME"
#define LABEL_M_STOP "LABEL_M_STOP"
#define LABEL_M_VOLUME "LABEL_M_VOLUME"

// Order
#define BUTTON_O_DELETE "BUTTON_O_DELETE"
#define BUTTON_O_EXIT "BUTTON_O_EXIT"
#define BUTTON_O_STOP "BUTTON_O_STOP"

#define EDIT_O_EXIT "EDIT_O_EXIT"
#define EDIT_O_STOP "EDIT_O_STOP"
#define EDIT_O_NAME "EDIT_O_NAME"

#define LABEL_O_EXIT "LABEL_O_EXIT"
#define LABEL_O_STOP "LABEL_O_STOP"
#define LABEL_O_NAME "LABEL_O_NAME"

// Position
#define BUTTON_P_CLOSE "BUTTON_P_CLOSE"

#define EDIT_P_NAME "EDIT_P_NAME"

#define LABEL_P_NAME "LABEL_P_NAME"

class Trade_Panel : public CAppDialog {
public:
  CButton button_brko;
  CButton button_grid;
  CButton button_market;
  CButton button_order;
  CButton button_position;
  CButton button_limit;

  // BRKO
  CButton button_b_order;

  CEdit edit_b_name;
  CEdit edit_b_count;
  CEdit edit_b_exit;
  CEdit edit_b_radius;
  CEdit edit_b_stop;
  CEdit edit_b_volume;

  CLabel label_b_name;
  CLabel label_b_count;
  CLabel label_b_exit;
  CLabel label_b_radius;
  CLabel label_b_stop;
  CLabel label_b_volume;

  // Grid
  CButton button_cal;
  CButton button_sell;
  CButton button_buy;

  CEdit edit_count;
  CEdit edit_prefix;
  CEdit edit_price_max;
  CEdit edit_price_min;
  CEdit edit_price_stop;
  CEdit edit_volume;

  CLabel label_count;
  CLabel label_prefix;
  CLabel label_price_max;
  CLabel label_price_min;
  CLabel label_price_stop;
  CLabel label_volume;

  // Limit
  CButton button_l_buy;
  CButton button_l_sell;

  CEdit edit_l_count;
  CEdit edit_l_exit;
  CEdit edit_l_name;
  CEdit edit_l_open;
  CEdit edit_l_stop;
  CEdit edit_l_volume;

  CLabel label_l_count;
  CLabel label_l_exit;
  CLabel label_l_name;
  CLabel label_l_open;
  CLabel label_l_stop;
  CLabel label_l_volume;

  // Market
  CButton button_m_buy;
  CButton button_m_info;
  CButton button_m_sell;

  CEdit edit_m_count;
  CEdit edit_m_exit;
  CEdit edit_m_name;
  CEdit edit_m_stop;
  CEdit edit_m_volume;

  CLabel label_m_count;
  CLabel label_m_exit;
  CLabel label_m_name;
  CLabel label_m_stop;
  CLabel label_m_volume;

  // Order
  CButton button_o_delete;
  CButton button_o_exit;
  CButton button_o_stop;

  CEdit edit_o_exit;
  CEdit edit_o_stop;
  CEdit edit_o_name;

  CLabel label_o_exit;
  CLabel label_o_stop;
  CLabel label_o_name;

  // Position
  CButton button_p_close;

  CEdit edit_p_name;

  CLabel label_p_name;

  Trade_Panel(void);
  ~Trade_Panel(void);

  virtual bool Create(const long chart, const string name, const int subwin,
                      const int x1, const int y1, const int x2, const int y2);

  virtual bool OnEvent(const int id, const long &lparam, const double &dparam,
                       const string &sparam);

  virtual bool on_click_button_brko();
  virtual bool on_click_button_grid();
  virtual bool on_click_button_market();
  virtual bool on_click_button_order();
  virtual bool on_click_button_position();
  virtual bool on_click_button_limit();

  virtual bool on_click_button_brko_order();

  virtual bool on_click_button_grid_buy();
  virtual bool on_click_button_grid_cal();
  virtual bool on_click_button_grid_sell();

  virtual bool on_click_button_limit_buy();
  virtual bool on_click_button_limit_sell();

  virtual bool on_click_button_market_buy();
  virtual bool on_click_button_market_info();
  virtual bool on_click_button_market_sell();

  virtual bool on_click_button_order_delete();
  virtual bool on_click_button_order_update_exit();
  virtual bool on_click_button_order_update_stop();

  virtual bool on_click_button_position_close();

  virtual bool render_brko();
  virtual bool render_grid();
  virtual bool render_market();
  virtual bool render_menu();
  virtual bool render_order();
  virtual bool render_position();
  virtual bool render_limit();

  virtual void destroy_tabs();
  virtual void destroy_brko();
  virtual void destroy_grid();
  virtual void destroy_market();
  virtual void destroy_order();
  virtual void destroy_position();
  virtual void destroy_limit();

  virtual void print(const Input_Burst &in);
};

bool Trade_Panel::OnEvent(const int id, const long &lparam,
                          const double &dparam, const string &sparam) {
  if (id == CHARTEVENT_CUSTOM + ON_CLICK) {
    // Menu
    if (sparam == button_brko.Name())
      return on_click_button_brko();
    if (sparam == button_grid.Name())
      return on_click_button_grid();
    if (sparam == button_market.Name())
      return on_click_button_market();
    if (sparam == button_order.Name())
      return on_click_button_order();
    if (sparam == button_position.Name())
      return on_click_button_position();
    if (sparam == button_limit.Name())
      return on_click_button_limit();

    // BRKO
    if (sparam == button_b_order.Name())
      return on_click_button_brko_order();

    // Grid
    if (sparam == button_buy.Name())
      return on_click_button_grid_buy();
    if (sparam == button_cal.Name())
      return on_click_button_grid_cal();
    if (sparam == button_sell.Name())
      return on_click_button_grid_sell();

    // Market
    if (sparam == button_m_buy.Name())
      return on_click_button_market_buy();
    if (sparam == button_m_info.Name())
      return on_click_button_market_info();
    if (sparam == button_m_sell.Name())
      return on_click_button_market_sell();

    // Order
    if (sparam == button_o_exit.Name())
      return on_click_button_order_update_exit();
    if (sparam == button_o_stop.Name())
      return on_click_button_order_update_stop();
    if (sparam == button_o_delete.Name())
      return on_click_button_order_delete();

    // Position
    if (sparam == button_p_close.Name())
      return on_click_button_position_close();

    // Limit
    if (sparam == button_l_buy.Name())
      return on_click_button_limit_buy();
    if (sparam == button_l_sell.Name())
      return on_click_button_limit_sell();
  }

  return CAppDialog::OnEvent(id, lparam, dparam, sparam);
}

Trade_Panel::Trade_Panel(void) {}
Trade_Panel::~Trade_Panel(void) {}

bool Trade_Panel::Create(const long chart, const string name, const int subwin,
                         const int x1, const int y1, const int x2,
                         const int y2) {
  if (!CAppDialog::Create(chart, name, subwin, x1, y1, x2, y2))
    return false;

  if (!render_menu())
    return false;
  if (!render_market())
    return false;

  return true;
}

void Trade_Panel::destroy_tabs() {
  destroy_brko();
  destroy_grid();
  destroy_limit();
  destroy_market();
  destroy_order();
  destroy_position();
}

bool Trade_Panel::on_click_button_brko() {
  destroy_tabs();

  return render_brko();
}

bool Trade_Panel::on_click_button_grid() {
  destroy_tabs();

  return render_grid();
}

bool Trade_Panel::on_click_button_market() {
  destroy_tabs();

  return render_market();
}

bool Trade_Panel::on_click_button_order() {
  destroy_tabs();

  return render_order();
}

bool Trade_Panel::on_click_button_position() {
  destroy_tabs();

  return render_position();
}

bool Trade_Panel::on_click_button_limit() {
  destroy_tabs();

  return render_limit();
}

bool Trade_Panel::on_click_button_brko_order() {
  Input_Trade_Panel in = {};

  in.profit_p = StringToDouble(edit_b_exit.Text()) * 0.01;
  in.radius_p = StringToDouble(edit_b_radius.Text()) * 0.01;
  in.risk_p = StringToDouble(edit_b_stop.Text()) * 0.01;
  in.volume = StringToDouble(edit_b_volume.Text());
  in.count = (int)StringToInteger(edit_b_count.Text());
  in.prefix = edit_b_name.Text();

  Trade::stop_buy(in);
  Trade::stop_sell(in);

  return true;
}

bool Trade_Panel::on_click_button_grid_buy() {
  Input_Trade_Panel in = {};

  in.count = (int)StringToInteger(edit_count.Text());
  in.price_max = StringToDouble(edit_price_max.Text());
  in.price_min = StringToDouble(edit_price_min.Text());
  in.price_stop = StringToDouble(edit_price_stop.Text());
  in.volume = StringToDouble(edit_volume.Text());
  in.prefix = StringFormat("%sBU", edit_prefix.Text());

  if (in.price_max <= in.price_min)
    return false;
  if (in.price_min <= in.price_stop)
    return false;

  Trade::grid_buy(in);

  return true;
}

bool Trade_Panel::on_click_button_grid_cal() {
  Input_Trade_Panel in = {};

  in.count = (int)StringToInteger(edit_count.Text());
  in.price_max = StringToDouble(edit_price_max.Text());
  in.price_min = StringToDouble(edit_price_min.Text());
  in.price_stop = StringToDouble(edit_price_stop.Text());
  in.volume = StringToDouble(edit_volume.Text());

  Trade::calculate(in);

  return true;
}

bool Trade_Panel::on_click_button_grid_sell() {
  Input_Trade_Panel in = {};

  in.count = (int)StringToInteger(edit_count.Text());
  in.price_max = StringToDouble(edit_price_max.Text());
  in.price_min = StringToDouble(edit_price_min.Text());
  in.price_stop = StringToDouble(edit_price_stop.Text());
  in.volume = StringToDouble(edit_volume.Text());
  in.prefix = StringFormat("%sBE", edit_prefix.Text());

  if (in.price_max <= in.price_min)
    return false;
  if (in.price_max >= in.price_stop)
    return false;

  Trade::grid_sell(in);

  return true;
}

bool Trade_Panel::on_click_button_limit_buy() {
  Input_Trade_Panel in = {};

  in.prefix = edit_l_name.Text();
  in.price_exit = StringToDouble(edit_l_exit.Text());
  in.price_open = StringToDouble(edit_l_open.Text());
  in.price_stop = StringToDouble(edit_l_stop.Text());
  in.volume = StringToDouble(edit_l_volume.Text());
  in.count = (int)StringToInteger(edit_l_count.Text());

  Trade::limit_buy(in);

  return true;
}

bool Trade_Panel::on_click_button_limit_sell() {
  Input_Trade_Panel in = {};

  in.prefix = edit_l_name.Text();
  in.price_exit = StringToDouble(edit_l_exit.Text());
  in.price_open = StringToDouble(edit_l_open.Text());
  in.price_stop = StringToDouble(edit_l_stop.Text());
  in.volume = StringToDouble(edit_l_volume.Text());
  in.count = (int)StringToInteger(edit_l_count.Text());

  Trade::limit_sell(in);

  return true;
}

bool Trade_Panel::on_click_button_market_buy() {
  Input_Trade_Panel in = {};

  in.prefix = edit_m_name.Text();
  in.price_exit = StringToDouble(edit_m_exit.Text());
  in.price_stop = StringToDouble(edit_m_stop.Text());
  in.volume = StringToDouble(edit_m_volume.Text());
  in.count = (int)StringToInteger(edit_m_count.Text());

  Trade::market_buy(in);

  return true;
}

bool Trade_Panel::on_click_button_market_info() {
  Input_Trade_Panel in = {};

  in.symbol = _Symbol;

  Trade::info(in);

  return true;
}

bool Trade_Panel::on_click_button_market_sell() {
  Input_Trade_Panel in = {};

  in.prefix = edit_m_name.Text();
  in.price_exit = StringToDouble(edit_m_exit.Text());
  in.price_stop = StringToDouble(edit_m_stop.Text());
  in.volume = StringToDouble(edit_m_volume.Text());
  in.count = (int)StringToInteger(edit_m_count.Text());

  Trade::market_sell(in);

  return true;
}

bool Trade_Panel::on_click_button_order_delete() {
  Input_Trade_Panel in = {};

  in.prefix = edit_o_name.Text();

  Trade::delete_order(in);

  return true;
}

bool Trade_Panel::on_click_button_order_update_exit() {
  Input_Trade_Panel in = {};

  in.symbol = _Symbol;
  in.prefix = edit_o_name.Text();
  in.price_exit = StringToDouble(edit_o_exit.Text());

  Trade::update_exit(in);

  return true;
}

bool Trade_Panel::on_click_button_order_update_stop() {
  Input_Trade_Panel in = {};

  in.symbol = _Symbol;
  in.prefix = edit_o_name.Text();
  in.price_stop = StringToDouble(edit_o_stop.Text());

  Trade::update_stop(in);

  return true;
}

bool Trade_Panel::on_click_button_position_close() {
  Input_Trade_Panel in = {};

  in.prefix = edit_p_name.Text();

  Print(in.prefix);

  Trade::close_position(in);

  return true;
}

bool Trade_Panel::render_brko() {
  label_b_count.Create(0, LABEL_B_COUNT, 0, 10, 50, 50, 70);
  label_b_count.Text("Count");

  edit_b_count.Create(0, EDIT_B_COUNT, 0, 60, 50, 140, 70);
  edit_b_count.Text("2");

  label_b_volume.Create(0, LABEL_B_VOLUME, 0, 180, 50, 220, 70);
  label_b_volume.Text("Volume");

  edit_b_volume.Create(0, EDIT_B_VOLUME, 0, 230, 50, 310, 70);
  edit_b_volume.Text("2.5");

  label_b_exit.Create(0, LABEL_B_EXIT, 0, 10, 80, 50, 100);
  label_b_exit.Text("Exit %");

  edit_b_exit.Create(0, EDIT_B_EXIT, 0, 60, 80, 140, 100);
  edit_b_exit.Text("0.5");

  label_b_stop.Create(0, LABEL_B_STOP, 0, 180, 80, 220, 100);
  label_b_stop.Text("Stop %");

  edit_b_stop.Create(0, EDIT_B_STOP, 0, 230, 80, 310, 100);
  edit_b_stop.Text("0.5");

  label_b_name.Create(0, LABEL_B_NAME, 0, 10, 110, 50, 130);
  label_b_name.Text("Name");

  edit_b_name.Create(0, EDIT_B_NAME, 0, 60, 110, 140, 130);
  edit_b_name.Text("BRKO");

  label_b_radius.Create(0, LABEL_B_RADIUS, 0, 180, 110, 220, 130);
  label_b_radius.Text("Radius");

  edit_b_radius.Create(0, EDIT_B_RADIUS, 0, 230, 110, 310, 130);
  edit_b_radius.Text("0.3");

  button_b_order.Create(0, BUTTON_B_ORDER, 0, 10, 150, 140, 170);
  button_b_order.Text("Order");

  return Add(edit_b_count) && Add(edit_b_exit) && Add(edit_b_name) &&
         Add(edit_b_radius) && Add(edit_b_stop) && Add(edit_b_volume)

         && Add(label_b_count) && Add(label_b_exit) && Add(label_b_name) &&
         Add(label_b_radius) && Add(label_b_stop) && Add(label_b_volume)

         && Add(button_b_order);
}

bool Trade_Panel::render_grid(void) {
  double a = NormalizeDouble(ATR_Indicator::get(_Symbol, PERIOD_H4, 14), 2);
  double e = NormalizeDouble(EMA_Indicator::get(_Symbol, PERIOD_H4, 21), 2);
  double r = NormalizeDouble(a * 2, 2);
  double x = NormalizeDouble(e + r, 2);
  double n = NormalizeDouble(e - r, 2);

  label_count.Create(0, LABEL_COUNT, 0, 10, 50, 50, 70);
  label_count.Text("Count");

  edit_count.Create(0, EDIT_COUNT, 0, 60, 50, 140, 70);
  edit_count.Text("4");

  label_volume.Create(0, LABEL_VOLUME, 0, 180, 50, 220, 70);
  label_volume.Text("Volume");

  edit_volume.Create(0, EDIT_VOLUME, 0, 230, 50, 310, 70);
  edit_volume.Text("0.1");

  label_price_max.Create(0, LABEL_PRICE_MAX, 0, 10, 80, 50, 100);
  label_price_max.Text("Max");

  edit_price_max.Create(0, EDIT_PRICE_MAX, 0, 60, 80, 140, 100);
  edit_price_max.Text((string)x);

  label_price_min.Create(0, LABEL_PRICE_MIN, 0, 180, 80, 220, 100);
  label_price_min.Text("Min");

  edit_price_min.Create(0, EDIT_PRICE_MIN, 0, 230, 80, 310, 100);
  edit_price_min.Text((string)n);

  label_price_stop.Create(0, LABEL_PRICE_STOP, 0, 10, 110, 50, 130);
  label_price_stop.Text("Stop");

  edit_price_stop.Create(0, EDIT_PRICE_STOP, 0, 60, 110, 140, 130);
  edit_price_stop.Text("0");

  label_prefix.Create(0, LABEL_PREFIX, 0, 180, 110, 220, 130);
  label_prefix.Text("Prefix");

  edit_prefix.Create(0, EDIT_PREFIX, 0, 230, 110, 310, 130);
  edit_prefix.Text("GM");

  button_buy.Create(0, BUTTON_BUY, 0, 10, 150, 140, 170);
  button_buy.Text("Buy");

  button_sell.Create(0, BUTTON_SELL, 0, 180, 150, 310, 170);
  button_sell.Text("Sell");

  button_cal.Create(0, BUTTON_CAL, 0, 10, 180, 140, 200);
  button_cal.Text("Calculate");

  if (!Add(label_count))
    return false;
  if (!Add(edit_count))
    return false;

  if (!Add(label_volume))
    return false;
  if (!Add(edit_volume))
    return false;

  if (!Add(label_price_max))
    return false;
  if (!Add(edit_price_max))
    return false;

  if (!Add(label_price_min))
    return false;
  if (!Add(edit_price_min))
    return false;

  if (!Add(label_price_stop))
    return false;
  if (!Add(edit_price_stop))
    return false;

  if (!Add(label_prefix))
    return false;
  if (!Add(edit_prefix))
    return false;

  if (!Add(button_buy))
    return false;
  if (!Add(button_sell))
    return false;

  if (!Add(button_cal))
    return false;

  return true;
}

bool Trade_Panel::render_limit() {
  label_l_count.Create(0, LABEL_L_COUNT, 0, 10, 50, 50, 70);
  label_l_count.Text("Count");

  edit_l_count.Create(0, EDIT_L_COUNT, 0, 60, 50, 140, 70);
  edit_l_count.Text("1");

  label_l_volume.Create(0, LABEL_L_VOLUME, 0, 180, 50, 220, 70);
  label_l_volume.Text("Volume");

  edit_l_volume.Create(0, EDIT_L_VOLUME, 0, 230, 50, 310, 70);
  edit_l_volume.Text("1.0");

  label_l_exit.Create(0, LABEL_L_EXIT, 0, 10, 80, 50, 100);
  label_l_exit.Text("Exit");

  edit_l_exit.Create(0, EDIT_L_EXIT, 0, 60, 80, 140, 100);
  edit_l_exit.Text("0");

  label_l_stop.Create(0, LABEL_L_STOP, 0, 180, 80, 220, 100);
  label_l_stop.Text("Stop");

  edit_l_stop.Create(0, EDIT_L_STOP, 0, 230, 80, 310, 100);
  edit_l_stop.Text("0");

  label_l_name.Create(0, LABEL_L_NAME, 0, 10, 110, 50, 130);
  label_l_name.Text("Name");

  edit_l_name.Create(0, EDIT_L_NAME, 0, 60, 110, 140, 130);
  edit_l_name.Text("LMT");

  label_l_open.Create(0, LABEL_L_OPEN, 0, 180, 110, 220, 130);
  label_l_open.Text("Open");

  edit_l_open.Create(0, EDIT_L_OPEN, 0, 230, 110, 310, 130);
  edit_l_open.Text((string)SymbolInfoDouble(_Symbol, SYMBOL_ASK));

  button_l_buy.Create(0, BUTTON_L_BUY, 0, 10, 150, 140, 170);
  button_l_buy.Text("Buy");

  button_l_sell.Create(0, BUTTON_L_SELL, 0, 180, 150, 310, 170);
  button_l_sell.Text("Sell");

  return Add(edit_l_count) && Add(edit_l_exit) && Add(edit_l_name) &&
         Add(edit_l_open) && Add(edit_l_stop) && Add(edit_l_volume)

         && Add(label_l_count) && Add(label_l_exit) && Add(label_l_name) &&
         Add(label_l_open) && Add(label_l_stop) && Add(label_l_volume)

         && Add(button_l_buy) && Add(button_l_sell);
}

bool Trade_Panel::render_market() {
  label_m_count.Create(0, LABEL_M_COUNT, 0, 10, 50, 50, 70);
  label_m_count.Text("Count");

  edit_m_count.Create(0, EDIT_M_COUNT, 0, 60, 50, 140, 70);
  edit_m_count.Text("2");

  label_m_volume.Create(0, LABEL_M_VOLUME, 0, 180, 50, 220, 70);
  label_m_volume.Text("Volume");

  edit_m_volume.Create(0, EDIT_M_VOLUME, 0, 230, 50, 310, 70);
  edit_m_volume.Text("2.0");

  label_m_exit.Create(0, LABEL_M_EXIT, 0, 10, 80, 50, 100);
  label_m_exit.Text("Exit");

  edit_m_exit.Create(0, EDIT_M_EXIT, 0, 60, 80, 140, 100);
  edit_m_exit.Text("0");

  label_m_stop.Create(0, LABEL_M_STOP, 0, 180, 80, 220, 100);
  label_m_stop.Text("Stop");

  edit_m_stop.Create(0, EDIT_M_STOP, 0, 230, 80, 310, 100);
  edit_m_stop.Text("0");

  label_m_name.Create(0, LABEL_M_NAME, 0, 10, 110, 50, 130);
  label_m_name.Text("Name");

  edit_m_name.Create(0, EDIT_M_NAME, 0, 60, 110, 140, 130);
  edit_m_name.Text("MRK");

  button_m_buy.Create(0, BUTTON_M_BUY, 0, 10, 150, 140, 170);
  button_m_buy.Text("Buy");

  button_m_sell.Create(0, BUTTON_M_SELL, 0, 180, 150, 310, 170);
  button_m_sell.Text("Sell");

  button_m_info.Create(0, BUTTON_M_INFO, 0, 10, 180, 140, 200);
  button_m_info.Text("Info");

  return Add(edit_m_count) && Add(edit_m_exit) && Add(edit_m_name) &&
         Add(edit_m_stop) && Add(edit_m_volume)

         && Add(label_m_count) && Add(label_m_exit) && Add(label_m_name) &&
         Add(label_m_stop) && Add(label_m_volume)

         && Add(button_m_buy) && Add(button_m_sell) && Add(button_m_info);
}

bool Trade_Panel::render_menu() {
  button_brko.Create(0, BUTTON_BRKO, 0, 10, 10, 50, 30);
  button_grid.Create(0, BUTTON_GRID, 0, 61, 10, 101, 30);
  button_limit.Create(0, BUTTON_LIMIT, 0, 112, 10, 152, 30);
  button_market.Create(0, BUTTON_MARKET, 0, 163, 10, 203, 30);
  button_order.Create(0, BUTTON_ORDER, 0, 214, 10, 254, 30);
  button_position.Create(0, BUTTON_POSITION, 0, 265, 10, 305, 30);

  button_brko.Text("B");
  button_grid.Text("G");
  button_limit.Text("L");
  button_market.Text("M");
  button_order.Text("O");
  button_position.Text("P");

  return Add(button_brko) && Add(button_grid) && Add(button_limit) &&
         Add(button_market) && Add(button_order) && Add(button_position);
}

bool Trade_Panel::render_order() {
  label_o_name.Create(0, LABEL_O_NAME, 0, 10, 50, 50, 70);
  label_o_name.Text("Name");

  edit_o_name.Create(0, EDIT_O_NAME, 0, 60, 50, 140, 70);
  edit_o_name.Text("");

  label_o_exit.Create(0, LABEL_O_EXIT, 0, 10, 80, 50, 100);
  label_o_exit.Text("Exit");

  edit_o_exit.Create(0, EDIT_O_EXIT, 0, 60, 80, 140, 100);
  edit_o_exit.Text("0");

  label_o_stop.Create(0, LABEL_O_STOP, 0, 180, 80, 220, 100);
  label_o_stop.Text("Stop");

  edit_o_stop.Create(0, EDIT_O_STOP, 0, 230, 80, 310, 100);
  edit_o_stop.Text("0");

  button_o_exit.Create(0, BUTTON_O_EXIT, 0, 10, 150, 140, 170);
  button_o_exit.Text("Update Exit");

  button_o_stop.Create(0, BUTTON_O_STOP, 0, 180, 150, 310, 170);
  button_o_stop.Text("Update Stop");

  button_o_delete.Create(0, BUTTON_O_DELETE, 0, 10, 180, 140, 200);
  button_o_delete.Text("Delete Order");

  if (!Add(label_o_name))
    return false;
  if (!Add(edit_o_name))
    return false;

  if (!Add(label_o_exit))
    return false;
  if (!Add(edit_o_exit))
    return false;

  if (!Add(label_o_stop))
    return false;
  if (!Add(edit_o_stop))
    return false;

  if (!Add(button_o_exit))
    return false;
  if (!Add(button_o_stop))
    return false;

  if (!Add(button_o_delete))
    return false;

  return true;
}

bool Trade_Panel::render_position() {
  label_p_name.Create(0, LABEL_P_NAME, 0, 10, 50, 50, 70);
  label_p_name.Text("Name");

  edit_p_name.Create(0, EDIT_P_NAME, 0, 60, 50, 140, 70);
  edit_p_name.Text("");

  button_p_close.Create(0, BUTTON_P_CLOSE, 0, 10, 150, 140, 170);
  button_p_close.Text("Close Position");

  if (!Add(label_p_name))
    return false;
  if (!Add(edit_p_name))
    return false;
  if (!Add(button_p_close))
    return false;

  return true;
}

void Trade_Panel::destroy_brko() {
  button_b_order.Destroy();

  edit_b_count.Destroy();
  edit_b_exit.Destroy();
  edit_b_name.Destroy();
  edit_b_radius.Destroy();
  edit_b_stop.Destroy();
  edit_b_volume.Destroy();

  label_b_count.Destroy();
  label_b_exit.Destroy();
  label_b_name.Destroy();
  label_b_radius.Destroy();
  label_b_stop.Destroy();
  label_b_volume.Destroy();
}

void Trade_Panel::destroy_grid() {
  button_buy.Destroy();
  button_cal.Destroy();
  button_sell.Destroy();

  edit_count.Destroy();
  edit_prefix.Destroy();
  edit_price_max.Destroy();
  edit_price_min.Destroy();
  edit_price_stop.Destroy();
  edit_volume.Destroy();

  label_count.Destroy();
  label_prefix.Destroy();
  label_price_max.Destroy();
  label_price_min.Destroy();
  label_price_stop.Destroy();
  label_volume.Destroy();
}

void Trade_Panel::destroy_limit() {
  button_l_buy.Destroy();
  button_l_sell.Destroy();

  edit_l_count.Destroy();
  edit_l_exit.Destroy();
  edit_l_name.Destroy();
  edit_l_open.Destroy();
  edit_l_stop.Destroy();
  edit_l_volume.Destroy();

  label_l_count.Destroy();
  label_l_exit.Destroy();
  label_l_name.Destroy();
  label_l_open.Destroy();
  label_l_stop.Destroy();
  label_l_volume.Destroy();
}

void Trade_Panel::destroy_market() {
  button_m_buy.Destroy();
  button_m_info.Destroy();
  button_m_sell.Destroy();

  edit_m_count.Destroy();
  edit_m_exit.Destroy();
  edit_m_name.Destroy();
  edit_m_stop.Destroy();
  edit_m_volume.Destroy();

  label_m_count.Destroy();
  label_m_exit.Destroy();
  label_m_name.Destroy();
  label_m_stop.Destroy();
  label_m_volume.Destroy();
}

void Trade_Panel::destroy_order() {
  button_o_delete.Destroy();
  button_o_exit.Destroy();
  button_o_stop.Destroy();

  edit_o_name.Destroy();
  edit_o_exit.Destroy();
  edit_o_stop.Destroy();

  label_o_name.Destroy();
  label_o_exit.Destroy();
  label_o_stop.Destroy();
}

void Trade_Panel::destroy_position() {
  button_p_close.Destroy();

  edit_p_name.Destroy();

  label_p_name.Destroy();
}
