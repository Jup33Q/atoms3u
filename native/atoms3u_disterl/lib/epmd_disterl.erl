-module(epmd_disterl).
-moduledoc "Owns Wi-Fi, epmd, net_kernel, cookie setup, and distribution recovery.".

-export([start/0]).

-define(ATOMS3U_SERVER, 'Elixir.AtomS3UServer').
-define(ROLLER_CAN_SERVER, 'Elixir.Grove.RollerCANServer').
-define(RGB_SERVER, 'Elixir.RGBServer').
-define(NODE, 'atoms3u@YOURIP').

-doc "Starts the board supervisor and distribution manager.".
start() ->
    process_flag(trap_exit, true),
    register(disterl, self()),
    {SupPid, SupMon} = start_supervisor(),
    State = #{
        sup_pid => SupPid,
        sup_mon => SupMon,
        epmd_pid => undefined,
        epmd_mon => undefined,
        net_pid => undefined,
        net_mon => undefined,
        network_ready => false
    },
    io:format("Wi-Fi distribution manager started~n"),
    loop(State).

start_supervisor() ->
    {ok, Pid} = ?ATOMS3U_SERVER:start(),
    {Pid, erlang:monitor(process, Pid)}.

loop(State0) ->
    State1 = ensure_distribution(State0),
    receive
        quit ->
            catch gen_server:call(?ROLLER_CAN_SERVER, emergency_stop),
            ok;
        {disterl_health, From, Ref} ->
            From ! {Ref, health()},
            loop(State1);
        {'DOWN', Mon, process, Pid, Reason} ->
            loop(handle_down(Mon, Pid, Reason, State1));
        {'EXIT', Pid, Reason} ->
            io:format("Linked service exit pid=~p reason=~p~n", [Pid, Reason]),
            loop(State1);
        _ ->
            loop(State1)
    after 1000 ->
        loop(State1)
    end.

handle_down(Mon, Pid, Reason, State) ->
    SupMon = maps:get(sup_mon, State),
    NetMon = maps:get(net_mon, State),
    EpmdMon = maps:get(epmd_mon, State),
    case Mon of
        SupMon ->
            io:format("AtomS3UServer down reason=~p; restarting~n", [Reason]),
            {NewPid, NewMon} = start_supervisor(),
            State#{sup_pid => NewPid, sup_mon => NewMon};
        NetMon ->
            io:format("net_kernel down reason=~p; distribution will restart~n", [Reason]),
            State#{net_pid => undefined, net_mon => undefined};
        EpmdMon ->
            io:format("epmd down reason=~p; distribution will restart~n", [Reason]),
            State#{epmd_pid => undefined, epmd_mon => undefined};
        _ ->
            io:format("Unmatched DOWN pid=~p reason=~p~n", [Pid, Reason]),
            State
    end.

ensure_distribution(State0) ->
    State1 = ensure_network(State0),
    case maps:get(network_ready, State1) of
        false -> State1;
        true ->
            State2 = ensure_epmd(State1),
            case whereis(epmd) of
                undefined -> State2;
                _ -> ensure_net_kernel(State2)
            end
    end.

ensure_network(State) ->
    case maps:get(network_ready, State) of
        true -> State;
        false ->
            Creds = [{ssid, "YOUR_WIFI_SSID"}, {psk, "YOUR_WIFI_PASSWORD"}],
            case network:wait_for_sta(Creds, 30000) of
                {ok, {Address, _Netmask, _Gateway}} ->
                    io:format("Wi-Fi ready address=~p~n", [Address]),
                    State#{network_ready => true};
                {error, {already_started, _Pid}} ->
                    io:format("Wi-Fi already started; resuming distribution~n"),
                    State#{network_ready => true};
                Error ->
                    io:format("Wi-Fi start failed: ~p~n", [Error]),
                    State
            end
    end.

ensure_epmd(State) ->
    Current = whereis(epmd),
    Known = maps:get(epmd_pid, State),
    case Current of
        undefined ->
            case catch epmd:start_link([]) of
                {ok, Pid} -> monitor_epmd(Pid, State);
                {error, {already_started, Pid}} -> monitor_epmd(Pid, State);
                Other ->
                    io:format("epmd start failed: ~p~n", [Other]),
                    State
            end;
        Known -> State;
        Pid -> monitor_epmd(Pid, State)
    end.

monitor_epmd(Pid, State) ->
    demonitor(maps:get(epmd_mon, State)),
    State#{epmd_pid => Pid, epmd_mon => erlang:monitor(process, Pid)}.

ensure_net_kernel(State) ->
    Current = whereis(net_kernel),
    Known = maps:get(net_pid, State),
    case Current of
        undefined ->
            case catch net_kernel:start(?NODE, #{name_domain => longnames}) of
                {ok, Pid} -> monitor_net_kernel(Pid, State);
                {error, {already_started, Pid}} -> monitor_net_kernel(Pid, State);
                Other ->
                    io:format("net_kernel start failed: ~p~n", [Other]),
                    State
            end;
        Known -> State;
        Pid -> monitor_net_kernel(Pid, State)
    end.

monitor_net_kernel(Pid, State) ->
    demonitor(maps:get(net_mon, State)),
    catch net_kernel:set_cookie(<<"AtomVM">>),
    io:format("Wi-Fi net_kernel ready pid=~p node=~p~n", [Pid, node()]),
    State#{net_pid => Pid, net_mon => erlang:monitor(process, Pid)}.

demonitor(undefined) -> ok;
demonitor(Mon) -> erlang:demonitor(Mon, [flush]).

health() ->
    #{
        node => node(),
        disterl_pid => self(),
        supervisor_alive => is_pid(whereis(?ATOMS3U_SERVER)),
        epmd_alive => is_pid(whereis(epmd)),
        net_kernel_alive => is_pid(whereis(net_kernel)),
        rollercan_alive => is_pid(whereis(?ROLLER_CAN_SERVER)),
        rgb_alive => is_pid(whereis(?RGB_SERVER))
    }.
